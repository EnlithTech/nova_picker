import Photos
import UIKit

class PhotoLibraryRepository {

    private let thumbnailProvider: ThumbnailProvider

    init(thumbnailProvider: ThumbnailProvider) {
        self.thumbnailProvider = thumbnailProvider
    }

    // ─────────────────────────────────────────────────────────
    // Permission
    // ─────────────────────────────────────────────────────────

    func checkPermission(mediaType: String) async -> String {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return mapAuthStatus(status)
    }

    func requestPermission(mediaType: String) async -> String {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return mapAuthStatus(status)
    }

    private func mapAuthStatus(_ status: PHAuthorizationStatus) -> String {
        switch status {
        case .authorized:      return "granted"
        case .limited:         return "limited"
        case .denied:          return "denied"
        case .restricted:      return "permanentlyDenied"
        case .notDetermined:   return "undetermined"
        @unknown default:      return "denied"
        }
    }

    // ─────────────────────────────────────────────────────────
    // Fetch assets
    // ─────────────────────────────────────────────────────────

    func fetchAssets(
        folderId: String?,
        mediaType: String,
        hdOnly: Bool,
        page: Int,
        pageSize: Int
    ) async throws -> [[String: Any?]] {

        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: false)
        ]
        fetchOptions.includeHiddenAssets = false
        fetchOptions.includeAllBurstAssets = false

        // ── Media type filter ────────────────────────────────
        let mediaTypeFilter: String
        switch mediaType {
        case "image": mediaTypeFilter = "mediaType == \(PHAssetMediaType.image.rawValue)"
        case "video": mediaTypeFilter = "mediaType == \(PHAssetMediaType.video.rawValue)"
        default:
            mediaTypeFilter = "mediaType == \(PHAssetMediaType.image.rawValue) OR " +
                              "mediaType == \(PHAssetMediaType.video.rawValue)"
        }

        // ── HD filter ────────────────────────────────────────
        var predicateParts = [mediaTypeFilter]
        if hdOnly {
            predicateParts.append("(pixelWidth >= 1080 OR pixelHeight >= 1080)")
        }

        fetchOptions.predicate = NSPredicate(
            format: predicateParts.joined(separator: " AND ")
        )

        // ── Fetch from collection or all ─────────────────────
        let fetchResult: PHFetchResult<PHAsset>

        if let folderId = folderId,
           folderId != "__nova_all_media__",
           folderId != "__nova_smart_recents__" {
            // Fetch from specific album
            let collectionFetch = PHAssetCollection.fetchAssetCollections(
                withLocalIdentifiers: [folderId],
                options: nil
            )
            if let collection = collectionFetch.firstObject {
                fetchResult = PHAsset.fetchAssets(in: collection, options: fetchOptions)
            } else {
                return []
            }
        } else {
            fetchResult = PHAsset.fetchAssets(with: fetchOptions)
        }

        // ── Paginate ─────────────────────────────────────────
        let totalCount = fetchResult.count
        let startIndex = page * pageSize
        guard startIndex < totalCount else { return [] }
        let endIndex = min(startIndex + pageSize, totalCount)

        var results: [[String: Any?]] = []

        for i in startIndex..<endIndex {
            let asset = fetchResult.object(at: i)
            let map = assetToMap(asset)
            results.append(map)
        }

        return results
    }

    // ─────────────────────────────────────────────────────────
    // Fetch folders
    // ─────────────────────────────────────────────────────────

    func fetchFolders(mediaType: String) async throws -> [[String: Any?]] {
        var results: [[String: Any?]] = []

        let collectionTypes: [(PHAssetCollectionType, PHAssetCollectionSubtype)] = [
            (.smartAlbum, .smartAlbumUserLibrary),
            (.smartAlbum, .smartAlbumFavorites),
            (.smartAlbum, .smartAlbumVideos),
            (.smartAlbum, .smartAlbumSelfPortraits),
            (.smartAlbum, .smartAlbumScreenshots),
            (.album, .albumRegular),
        ]

        let mediaTypeFilter: String
        switch mediaType {
        case "image":
            mediaTypeFilter = "mediaType == \(PHAssetMediaType.image.rawValue)"
        case "video":
            mediaTypeFilter = "mediaType == \(PHAssetMediaType.video.rawValue)"
        default:
            mediaTypeFilter = "mediaType == \(PHAssetMediaType.image.rawValue) OR " +
                              "mediaType == \(PHAssetMediaType.video.rawValue)"
        }

        let assetOptions = PHFetchOptions()
        assetOptions.predicate = NSPredicate(format: mediaTypeFilter)
        assetOptions.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: false)
        ]

        var seenIds = Set<String>()

        for (collectionType, subtype) in collectionTypes {
            let collections = PHAssetCollection.fetchAssetCollections(
                with: collectionType,
                subtype: subtype,
                options: nil
            )

            collections.enumerateObjects { collection, _, _ in
                guard !seenIds.contains(collection.localIdentifier) else { return }
                seenIds.insert(collection.localIdentifier)

                let assets = PHAsset.fetchAssets(in: collection, options: assetOptions)
                guard assets.count > 0 else { return }

                let coverAsset = assets.firstObject
                let coverMap = coverAsset.map { self.assetToMap($0) }

                let folder: [String: Any?] = [
                    "id": collection.localIdentifier,
                    "name": collection.localizedTitle ?? "Unknown",
                    "assetCount": assets.count,
                    "coverAssetId": coverMap?["id"] as? String,
                    "coverAssetPath": coverMap?["filePath"] as? String,
                    "coverAssetType": coverMap?["type"] as? String,
                    "isSmartRecents": false,
                    "isAllMedia": false,
                ]
                results.append(folder)
            }
        }

        // Sort by asset count descending
        results.sort {
            ($0["assetCount"] as? Int ?? 0) > ($1["assetCount"] as? Int ?? 0)
        }

        return results
    }

    // ─────────────────────────────────────────────────────────
    // Save to library
    // ─────────────────────────────────────────────────────────

    func saveToLibrary(
        filePath: String,
        mediaType: String
    ) async throws -> [String: Any?] {
        let url = URL(fileURLWithPath: filePath)

        try await PHPhotoLibrary.shared().performChanges {
            if mediaType == "video" {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            } else {
                PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
            }
        }

        let fileName = url.lastPathComponent
        return [
            "id": fileName,
            "type": mediaType,
            "fileName": fileName,
            "filePath": filePath,
            "fileSize": (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0,
            "width": 0,
            "height": 0,
            "durationMs": nil,
            "createdAt": Int(Date().timeIntervalSince1970 * 1000),
            "modifiedAt": Int(Date().timeIntervalSince1970 * 1000),
            "albumName": "",
            "mimeType": mediaType == "video" ? "video/mp4" : "image/jpeg",
            "isFromCamera": false,
        ]
    }

    // ─────────────────────────────────────────────────────────
    // Asset → Map
    // ─────────────────────────────────────────────────────────

    private func assetToMap(_ asset: PHAsset) -> [String: Any?] {
        let isVideo = asset.mediaType == .video
        let createdAt = asset.creationDate.map {
            Int($0.timeIntervalSince1970 * 1000)
        } ?? 0
        let modifiedAt = asset.modificationDate.map {
            Int($0.timeIntervalSince1970 * 1000)
        } ?? createdAt

        let durationMs: Int? = isVideo
            ? Int(asset.duration * 1000)
            : nil

        let resources = PHAssetResource.assetResources(for: asset)
        let fileName = resources.first?.originalFilename ?? "\(asset.localIdentifier).jpg"

        // Determine MIME type from filename extension
        let ext = (fileName as NSString).pathExtension.lowercased()
        let mimeType = mimeTypeFor(extension: ext, isVideo: isVideo)

        // File size from resource
        let fileSize = resources.first
            .flatMap { $0.value(forKey: "fileSize") as? Int } ?? 0

        return [
            "id": asset.localIdentifier,
            "type": isVideo ? "video" : "image",
            "fileName": fileName,
            "filePath": "phasset://\(asset.localIdentifier)",
            "fileSize": fileSize,
            "width": asset.pixelWidth,
            "height": asset.pixelHeight,
            "durationMs": durationMs,
            "createdAt": createdAt,
            "modifiedAt": modifiedAt,
            "albumName": "",
            "mimeType": mimeType,
            "isFromCamera": false,
        ]
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private func mimeTypeFor(extension ext: String, isVideo: Bool) -> String {
        switch ext {
        case "jpg", "jpeg": return "image/jpeg"
        case "png":         return "image/png"
        case "heic":        return "image/heic"
        case "heif":        return "image/heif"
        case "gif":         return "image/gif"
        case "webp":        return "image/webp"
        case "mp4":         return "video/mp4"
        case "mov":         return "video/quicktime"
        case "m4v":         return "video/x-m4v"
        default:            return isVideo ? "video/mp4" : "image/jpeg"
        }
    }
}