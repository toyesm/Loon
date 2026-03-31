import Foundation
import CoreImage
import CoreVideo
import AVFoundation
import os

// MARK: - Stream Compositor

/// GPU-accelerated compositor that overlays a circle-cropped camera feed (PiP bubble)
/// onto a screen capture frame using Core Image with Metal. The camera bubble is
/// positioned bottom-right by default and can be repositioned at runtime.
final class StreamCompositor {

    // MARK: Configuration

    /// The diameter of the camera bubble in output pixels.
    var bubbleDiameter: CGFloat = 240

    /// The position of the bubble center in output coordinates. If `nil`, defaults
    /// to bottom-right with `edgePadding` inset.
    var bubblePosition: CGPoint?

    /// The corner radius for the bubble. Values >= bubbleDiameter/2 produce a perfect circle.
    var bubbleCornerRadius: CGFloat = 120

    /// Padding from the screen edge when using the default bubble position.
    var edgePadding: CGFloat = 24

    // MARK: Private Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "StreamCompositor")

    /// Metal-backed CIContext for GPU-accelerated rendering.
    private let ciContext: CIContext = {
        if let metalDevice = MTLCreateSystemDefaultDevice() {
            return CIContext(mtlDevice: metalDevice, options: [
                .workingColorSpace: CGColorSpaceCreateDeviceRGB(),
                .highQualityDownsample: true
            ])
        }
        return CIContext(options: [
            .workingColorSpace: CGColorSpaceCreateDeviceRGB(),
            .highQualityDownsample: true
        ])
    }()

    /// Pixel buffer pool for reusing output buffers without repeated allocation.
    private var pixelBufferPool: CVPixelBufferPool?
    private var poolWidth: Int = 0
    private var poolHeight: Int = 0

    // MARK: - Public API

    /// Composites the screen buffer with a circle-cropped camera bubble overlay.
    ///
    /// - Parameters:
    ///   - screenBuffer: The screen capture sample buffer (background).
    ///   - cameraBuffer: The camera capture sample buffer (overlay). May be `nil` when
    ///     the camera hasn't delivered a frame yet; in that case only the screen is returned.
    ///   - outputSize: The desired output pixel dimensions.
    /// - Returns: A composited CVPixelBuffer, or `nil` if compositing fails.
    func composite(
        screenBuffer: CMSampleBuffer,
        cameraBuffer: CMSampleBuffer?,
        outputSize: CGSize
    ) -> CVPixelBuffer? {
        guard let screenPixelBuffer = CMSampleBufferGetImageBuffer(screenBuffer) else {
            logger.warning("Failed to get image buffer from screen sample buffer")
            return nil
        }

        // Build the base screen image, scaled to output size.
        var screenImage = CIImage(cvPixelBuffer: screenPixelBuffer)
        let screenExtent = screenImage.extent

        if screenExtent.size != outputSize {
            let scaleX = outputSize.width / screenExtent.width
            let scaleY = outputSize.height / screenExtent.height
            screenImage = screenImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        }

        // If no camera buffer, return screen-only.
        guard let cameraBuffer,
              let cameraPixelBuffer = CMSampleBufferGetImageBuffer(cameraBuffer) else {
            return renderToPixelBuffer(screenImage, size: outputSize)
        }

        // Build the circle-cropped camera bubble.
        let cameraImage = CIImage(cvPixelBuffer: cameraPixelBuffer)

        // Scale camera so its shortest side matches the bubble diameter, then center-crop.
        let cameraExtent = cameraImage.extent
        let bubbleScale = bubbleDiameter / min(cameraExtent.width, cameraExtent.height)
        var scaledCamera = cameraImage.transformed(by: CGAffineTransform(scaleX: bubbleScale, y: bubbleScale))

        let scaledExtent = scaledCamera.extent
        if scaledExtent.width != bubbleDiameter || scaledExtent.height != bubbleDiameter {
            let cropX = scaledExtent.origin.x + (scaledExtent.width - bubbleDiameter) / 2
            let cropY = scaledExtent.origin.y + (scaledExtent.height - bubbleDiameter) / 2
            scaledCamera = scaledCamera.cropped(to: CGRect(x: cropX, y: cropY, width: bubbleDiameter, height: bubbleDiameter))
        }

        // Mirror horizontally so the camera feels natural.
        scaledCamera = scaledCamera
            .transformed(by: CGAffineTransform(scaleX: -1, y: 1))
            .transformed(by: CGAffineTransform(
                translationX: scaledCamera.extent.origin.x * -2 + scaledCamera.extent.width,
                y: 0
            ))

        // Create a CIRadialGradient mask for circle cropping.
        let maskCenter = CIVector(x: scaledCamera.extent.midX, y: scaledCamera.extent.midY)
        let innerRadius = bubbleCornerRadius - 1  // Slight feathering for anti-aliased edges.
        let outerRadius = bubbleCornerRadius

        guard let radialGradient = CIFilter(name: "CIRadialGradient", parameters: [
            "inputCenter": maskCenter,
            "inputRadius0": innerRadius,
            "inputRadius1": outerRadius,
            "inputColor0": CIColor.white,
            "inputColor1": CIColor.clear
        ])?.outputImage else {
            logger.warning("Failed to create radial gradient mask")
            return renderToPixelBuffer(screenImage, size: outputSize)
        }

        // Crop the infinite gradient to the bubble rect.
        let croppedMask = radialGradient.cropped(to: scaledCamera.extent)

        // Apply the circular mask.
        guard let maskedCamera = CIFilter(name: "CIBlendWithMask", parameters: [
            kCIInputImageKey: scaledCamera,
            kCIInputBackgroundImageKey: CIImage.empty(),
            kCIInputMaskImageKey: croppedMask
        ])?.outputImage else {
            logger.warning("Failed to apply circle mask to camera image")
            return renderToPixelBuffer(screenImage, size: outputSize)
        }

        // Position the bubble. Default: bottom-right with padding (CIImage origin is bottom-left).
        let targetPosition = bubblePosition ?? CGPoint(
            x: outputSize.width - bubbleDiameter - edgePadding,
            y: edgePadding
        )

        let translatedCamera = maskedCamera.transformed(by: CGAffineTransform(
            translationX: targetPosition.x - maskedCamera.extent.origin.x,
            y: targetPosition.y - maskedCamera.extent.origin.y
        ))

        // Composite camera bubble over screen.
        let composited = translatedCamera.composited(over: screenImage)

        return renderToPixelBuffer(composited, size: outputSize)
    }

    // MARK: - Private Helpers

    /// Renders a CIImage into a CVPixelBuffer at the specified size, reusing a pool.
    private func renderToPixelBuffer(_ image: CIImage, size: CGSize) -> CVPixelBuffer? {
        let width = Int(size.width)
        let height = Int(size.height)

        let pixelBuffer = obtainPixelBuffer(width: width, height: height)
        guard let pixelBuffer else {
            logger.warning("Failed to obtain pixel buffer from pool")
            return nil
        }

        ciContext.render(
            image,
            to: pixelBuffer,
            bounds: CGRect(origin: .zero, size: size),
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )

        return pixelBuffer
    }

    /// Obtains a pixel buffer from the pool, creating or recreating the pool as needed.
    private func obtainPixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        if pixelBufferPool == nil || poolWidth != width || poolHeight != height {
            let attributes: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
                kCVPixelBufferMetalCompatibilityKey as String: true
            ]

            var pool: CVPixelBufferPool?
            let status = CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, attributes as CFDictionary, &pool)
            guard status == kCVReturnSuccess, let pool else {
                logger.error("Failed to create pixel buffer pool: \(status)")
                return nil
            }
            pixelBufferPool = pool
            poolWidth = width
            poolHeight = height
        }

        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pixelBufferPool!, &pixelBuffer)
        guard status == kCVReturnSuccess else {
            logger.error("Failed to create pixel buffer from pool: \(status)")
            return nil
        }
        return pixelBuffer
    }
}
