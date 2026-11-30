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
3. For AI image generation, follow the [proxy setup guide](proxy-server/README.md). The proxy requires Node.js 18 or newer. Set `HF_API_KEY` in the proxy's environment. In the project root, create a local `Secrets.xcconfig` with your proxy URL and matching `PROXY_SECRET`. Xcode loads it through `ProjectConfig.xcconfig`, and Git ignores the local file. In `.xcconfig` URLs, write the two slashes using an empty variable between them, as in `https:/$()/proxy.example.com`.
4. Build and run from Xcode.

## Access and permissions

Contact [Tola Oshomoji](https://github.com/TolaOshomoji) to request repository access or written permission to use, modify, or redistribute the project's source code or original assets. All rights reserved.
