import Foundation

/// 身体进化档案本地加密/私有目录图片管理（默认仅本地保存，绝不自动上传）
public enum EvolutionPhotoStore {
    public static func directoryURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = docs.appendingPathComponent("MimiAIFitness/EvolutionPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func saveJPEGData(_ data: Data, id: String) throws -> String {
        let filename = "\(id).jpg"
        let url = directoryURL().appendingPathComponent(filename)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return filename
    }

    public static func fileURL(for filename: String) -> URL {
        directoryURL().appendingPathComponent(filename)
    }

    public static func deleteFile(named filename: String) {
        let url = fileURL(for: filename)
        try? FileManager.default.removeItem(at: url)
    }
}
