// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// ImageStorageService.swift
// Handles saving and loading the AI-generated images on disk.
// I save to local Documents first, then also copy to iCloud Drive if it's available
// so images sync across devices when the user has iCloud set up.
// I store relative paths in SwiftData instead of full paths because the app
// container path can change and relative paths always work.

import Foundation
import UIKit

final class ImageStorageService {

    static let shared = ImageStorageService()

    // has to match what's in the entitlements file
    private let iCloudContainerID = "iCloud.dev.oshomoji.JournalPalacetest"

    // local Documents/journal_images/
    private var localRootURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("journal_images", isDirectory: true)
    }

    // iCloud Drive equivalent - nil if iCloud isn't available on this device
    private var iCloudRootURL: URL? {
        FileManager.default
            .url(forUbiquityContainerIdentifier: iCloudContainerID)?
            .appendingPathComponent("Documents/journal_images", isDirectory: true)
    }

    // returns the local folder for a given user, creating it if needed
    func userFolder(userID: String? = nil) -> URL {
        let folder = localRootURL.appendingPathComponent(userID ?? "local", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // same but for iCloud - returns nil if iCloud isn't set up
    private func iCloudUserFolder(userID: String? = nil) -> URL? {
        guard let root = iCloudRootURL else { return nil }
        let folder = root.appendingPathComponent(userID ?? "local", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // MARK: - Save

    // saves to local Documents and mirrors to iCloud if available
    // returns a relative path like "journal_images/local/abc123.png"
    @discardableResult
    func save(data: Data, filename: String? = nil, userID: String? = nil) throws -> String {
        let name = filename ?? (UUID().uuidString + ".png")

        // local save always happens first
        let localURL = userFolder(userID: userID).appendingPathComponent(name)
        try data.write(to: localURL, options: .atomic)

        // iCloud is best-effort - if it fails I don't want to break the whole save
        if let iCloudFolder = iCloudUserFolder(userID: userID) {
            let iCloudURL = iCloudFolder.appendingPathComponent(name)
            try? data.write(to: iCloudURL, options: .atomic)
        }

        // relative path so it still works if the container moves
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return localURL.path.replacingOccurrences(of: docs.path + "/", with: "")
    }

    // MARK: - Load

    // builds the full URL from a relative path
    func fullURL(for relativePath: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent(relativePath)
    }

    // tries local first, falls back to iCloud if the file isn't downloaded yet
    func load(relativePath: String) -> Data? {
        if let data = try? Data(contentsOf: fullURL(for: relativePath)) {
            return data
        }
        // check iCloud in case the file synced there but hasn't downloaded locally yet
        if let iCloudRoot = iCloudRootURL {
            let iCloudURL = iCloudRoot
                .deletingLastPathComponent()
                .appendingPathComponent(relativePath)
            if let data = try? Data(contentsOf: iCloudURL) {
                // cache locally so the next load is instant
                try? data.write(to: fullURL(for: relativePath), options: .atomic)
                return data
            }
        }
        return nil
    }

    func loadImage(relativePath: String) -> UIImage? {
        guard let data = load(relativePath: relativePath) else { return nil }
        return UIImage(data: data)
    }

    // MARK: - Delete

    func delete(relativePath: String) {
        try? FileManager.default.removeItem(at: fullURL(for: relativePath))
        if let iCloudRoot = iCloudRootURL {
            let iCloudURL = iCloudRoot
                .deletingLastPathComponent()
                .appendingPathComponent(relativePath)
            try? FileManager.default.removeItem(at: iCloudURL)
        }
    }

    // wipes everything for a user - used by the debug reset button in ProfileView
    func deleteAll(userID: String? = nil) {
        try? FileManager.default.removeItem(at: userFolder(userID: userID))
        if let iCloudFolder = iCloudUserFolder(userID: userID) {
            try? FileManager.default.removeItem(at: iCloudFolder)
        }
    }
}
