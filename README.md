# Journal Palace

Journal Palace is an iOS journaling app that turns written memories into a personal museum. Write an entry, choose an emotion, and review the AI-generated exhibit before adding it to your collection. The project was created for CSDS 392 at Case Western Reserve University.

## Features

- Write journal entries and tag them with an emotion.
- Preview the generated exhibit, then accept it or return to the draft to make changes.
- Explore exhibits in emotion-themed rooms and see your entries together in the Overall Room. Room summaries support 360° viewing.
- Search your archive and edit or delete past entries.
- Track your journaling streak and view your emotion breakdown.

## Project structure

| Path | Contents |
| --- | --- |
| [`JournalPalacetest.xcodeproj`](JournalPalacetest.xcodeproj) | Xcode project for the iOS app |
| [`JournalPalacetest/`](JournalPalacetest/) | SwiftUI screens, SwiftData models, SceneKit views, and exhibit generation services |
| [`proxy-server/`](proxy-server/) | Node.js and Express proxy for Hugging Face image generation |

The app stores journal entries and museum data locally using SwiftData and the device file system. AI image generation uses an external service. Prompts are derived from journal content.

## Development

1. On a Mac, open `JournalPalacetest.xcodeproj` in Xcode with an iOS 26.2 or newer SDK.
2. Select the `JournalPalacetest` scheme and an iOS simulator or device.
3. Follow the [proxy setup guide](proxy-server/README.md) to configure the server with your Hugging Face API key and a proxy secret.
4. Copy the app configuration template from the project root.

   ```sh
   cp Secrets.xcconfig.template Secrets.xcconfig
   ```

   Set `PROXY_SECRET` to the value in the proxy's `.env`. The default URL targets a proxy running on the same Mac as the iOS simulator. For a physical device, use a reachable HTTPS proxy URL, written as `https:/$()/proxy.example.com` in the configuration file.
5. Build and run from Xcode.

Debug and Release builds use the proxy for image generation and summarization. The Hugging Face API key belongs in the proxy environment. The proxy secret is included in the configured app binary, so use this shared-secret setup for development and trusted testers.

## Access and permissions

Contact [Tola Oshomoji](https://github.com/TolaOshomoji) to request repository access or written permission to use, modify, or redistribute the project's source code or original assets. All rights reserved.
