# Google Drive API Setup

ClipDrop can optionally upload recordings to Google Drive and generate shareable links. This guide walks through creating the required API credentials.

## Prerequisites

- A Google account.
- Access to the [Google Cloud Console](https://console.cloud.google.com/).

---

## Step 1: Create a Google Cloud Project

1. Go to **Google Cloud Console** > **Select a project** > **New Project**.
2. Name the project (e.g., `ClipDrop`).
3. Click **Create** and select the new project.

## Step 2: Enable the Google Drive API

1. Navigate to **APIs & Services** > **Library**.
2. Search for **Google Drive API**.
3. Click **Enable**.

## Step 3: Configure the OAuth Consent Screen

1. Go to **APIs & Services** > **OAuth consent screen**.
2. Select **External** (or **Internal** if this is for a Google Workspace organization).
3. Fill in the required fields:
   - **App name:** `ClipDrop`
   - **User support email:** your email address
   - **Developer contact information:** your email address
4. Click **Save and Continue**.
5. On the **Scopes** page, click **Add or Remove Scopes** and add:
   - `https://www.googleapis.com/auth/drive.file` -- allows the app to create and manage files it creates.
6. Click **Save and Continue** through the remaining steps.
7. Under **Test users**, add any Google accounts that should be able to use the integration during development.

> **Note:** While the app is in "Testing" mode only the listed test users can authenticate. To remove this restriction, submit the app for verification.

## Step 4: Create OAuth 2.0 Client Credentials

1. Go to **APIs & Services** > **Credentials**.
2. Click **Create Credentials** > **OAuth client ID**.
3. Set the application type to **Desktop app** (macOS native).
4. Name it (e.g., `ClipDrop macOS`).
5. Click **Create**.
6. A dialog displays your **Client ID** and **Client Secret**. Download the JSON file.

## Step 5: Add Credentials to ClipDrop

### Option A: Build-time configuration (recommended for contributors)

1. Copy the downloaded JSON to a file named `GoogleCredentials.json` in the project root.
2. The file should have this structure:

```json
{
  "installed": {
    "client_id": "xxxxxxxxxxxx-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.apps.googleusercontent.com",
    "client_secret": "GOCSPX-xxxxxxxxxxxxxxxxxxxxxxxx",
    "redirect_uris": ["urn:ietf:wg:oauth:2.0:oob", "http://localhost"],
    "auth_uri": "https://accounts.google.com/o/oauth2/auth",
    "token_uri": "https://oauth2.googleapis.com/token"
  }
}
```

3. The build system reads this file at compile time. **Do not commit this file to version control** -- it is listed in `.gitignore`.

### Option B: Environment variables (CI / automated builds)

Set the following environment variables before building:

```bash
export CLIPDROP_GOOGLE_CLIENT_ID="xxxxxxxxxxxx-xxxxxxxx.apps.googleusercontent.com"
export CLIPDROP_GOOGLE_CLIENT_SECRET="GOCSPX-xxxxxxxxxxxxxxxxxxxxxxxx"
```

The `GoogleDriveService` initializer reads these at runtime if `GoogleCredentials.json` is not bundled.

---

## Authentication Flow

ClipDrop uses the **OAuth 2.0 Authorization Code** flow with PKCE for desktop applications:

1. The user clicks **Connect Google Drive** in Settings.
2. ClipDrop opens the system browser to `accounts.google.com/o/oauth2/auth` with the `drive.file` scope.
3. A local HTTP server on `http://localhost:<random-port>` listens for the redirect.
4. After the user grants permission, Google redirects to localhost with an authorization code.
5. ClipDrop exchanges the code for access and refresh tokens.
6. Tokens are stored securely in the macOS Keychain under the `com.clipdrop.google-drive` service name.

### Token Refresh

The `GoogleDriveService` automatically refreshes expired access tokens using the stored refresh token. If the refresh token is revoked, the user is prompted to re-authenticate.

---

## Scopes

ClipDrop requests only the `drive.file` scope, which grants access exclusively to files created by the app. It cannot read, modify, or delete any other files in the user's Drive.

---

## Upload Behavior

| Setting | Default | Description |
|---------|---------|-------------|
| Auto-upload | Off | When enabled, recordings are uploaded automatically after processing. |
| Share link | On | Creates a "anyone with the link can view" share link after upload. |

Uploads use the Google Drive **resumable upload** protocol, which supports files of any size and automatically resumes on network failure.

---

## Revoking Access

To disconnect Google Drive:

1. Open ClipDrop **Settings** > **Integrations** > **Disconnect Google Drive**.
2. This deletes stored tokens from the Keychain.
3. Optionally, revoke the app's access from [Google Account Permissions](https://myaccount.google.com/permissions).

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Access blocked: ClipDrop has not completed the Google verification process" | Add your Google account as a test user in the Cloud Console (Step 3.7). |
| "redirect_uri_mismatch" | Ensure the OAuth client type is **Desktop app**, not **Web application**. |
| Upload fails with 403 | Verify the Drive API is enabled (Step 2) and the `drive.file` scope is configured. |
| Token refresh fails | The user may have revoked access. Click **Disconnect** then **Connect** again. |
| Build error: "GoogleCredentials.json not found" | Create the file per Step 5A, or set environment variables per Step 5B. |
