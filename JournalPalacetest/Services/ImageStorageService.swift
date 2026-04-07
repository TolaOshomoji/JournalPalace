// Services/ImageStorageService.swift
// Persists AI-generated images to the Documents directory.
// Folder structure is user-ID ready: journal_images/{userID}/{filename}.png
// When no userID is provided, images go into journal_images/local/

import Foundation
import UIKit

final class ImageStorageService {

    static let shared = ImageStorageService()

    // MARK: - Base directory

    /// Root folder: <Documents>/journal_images/
    private var rootURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("journal_images", isDirectory: true)
    }

    /// User-scoped folder: <Documents>/journal_images/{userID}/
    /// Pass nil (or leave blank) to use "local" until a real login system is added.
    func userFolder(userID: String? = nil) -> URL {
        let folder = rootURL.appendingPathComponent(userID ?? "local", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // MARK: - Save

    /// Saves PNG data to Documents and returns the relative path string
    /// (relative to Documents root so it stays valid if the app container moves).
    /// e.g. "journal_images/local/abc123.png"
    @discardableResult
    func save(data: Data, filename: String? = nil, userID: String? = nil) throws -> String {
        let name = filename ?? (UUID().uuidString + ".png")
        let fileURL = userFolder(userID: userID).appendingPathComponent(name)
        try data.write(to: fileURL, options: .atomic)

        // Return path relative to Documents so it's portable
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return fileURL.path.replacingOccurrences(of: docs.path + "/", with: "")
    }

    // MARK: - Load

    /// Resolves a relative path back to a full URL inside Documents.
    func fullURL(for relativePath: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent(relativePath)
    }

    /// Loads image data from a relative path.
    func load(relativePath: String) -> Data? {
        try? Data(contentsOf: fullURL(for: relativePath))
    }

    /// Loads a UIImage from a relative path.
    func loadImage(relativePath: String) -> UIImage? {
        guard let data = load(relativePath: relativePath) else { return nil }
        return UIImage(data: data)
    }

    // MARK: - Delete

    /// Deletes the image file at a relative path.
    func delete(relativePath: String) {
        try? FileManager.default.removeItem(at: fullURL(for: relativePath))
    }

    /// Deletes all images for a given userID (useful on logout).
    func deleteAll(userID: String? = nil) {
        try? FileManager.default.removeItem(at: userFolder(userID: userID))
    }
}
