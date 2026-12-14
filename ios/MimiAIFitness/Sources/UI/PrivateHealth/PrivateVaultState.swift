import Foundation
import SwiftUI

@MainActor
public final class PrivateVaultState: ObservableObject {
    public let repository: PrivateHealthRepository
    public let aiService = PrivateDeepSeekAIService()

    @Published public var isUnlocked = false
    @Published public var hasPasscode = false
    @Published public var profile = PrivateProfile()

    @Published public var measurements: [PrivateMeasurement] = []
    @Published public var photos: [PrivatePhoto] = []
    @Published public var healthLogs: [PrivateHealthLog] = []
    @Published public var testicularObservations: [PrivateTesticularObservation] = []

    // 两类行为彻底分离存储与统计
    @Published public var masturbationLogs: [PrivateMasturbationLog] = []
    @Published public var sexualActivityLogs: [PrivateSexualActivityLog] = []

    @Published public var reminders: [PrivateReminder] = []
    @Published public var reports: [PrivateHealthReport] = []
    @Published public var lastUnlockedAt: Date?

    public init(db: SQLiteDatabase) {
        self.repository = PrivateHealthRepository(db: db)
        self.hasPasscode = false
        self.profile = repository.loadProfile()
        self.isUnlocked = true
        self.lastUnlockedAt = Date()
        reloadDecryptedData()
    }

    public func unlockWithPasscode(_ code: String) -> Bool {
        if repository.crypto.verifyPasscode(code) {
            completeUnlock()
            return true
        }
        return false
    }

    public func unlockWithBiometrics() async -> String? {
        let result = await repository.crypto.authenticateWithBiometrics()
        switch result {
        case .success:
            completeUnlock()
            return nil
        case .failure(let err):
            return err.localizedDescription
        }
    }

    public func setupInitialPasscode(_ code: String) throws {
        try repository.crypto.setPasscode(code)
        hasPasscode = true
        var updated = profile
        updated.isPasswordEnabled = true
        updated.updatedAt = Date()
        try repository.saveProfile(updated)
        profile = updated
        completeUnlock()
    }

    private func completeUnlock() {
        isUnlocked = true
        lastUnlockedAt = Date()
        reloadDecryptedData()
    }

    public func lock() {
        isUnlocked = false
        // 锁定时清空内存中的明文私密数据
        measurements = []
        photos = []
        healthLogs = []
        testicularObservations = []
        masturbationLogs = []
        sexualActivityLogs = []
        reminders = []
        reports = []
    }

    public func checkAutoLockOnForeground() {
        guard isUnlocked, let last = lastUnlockedAt else { return }
        if Date().timeIntervalSince(last) >= Double(max(15, profile.autoLockSeconds)) {
            lock()
        }
    }

    public func reloadDecryptedData() {
        guard isUnlocked else { return }
        hasPasscode = repository.crypto.hasPasscode()
        profile = repository.loadProfile()
        measurements = (try? repository.fetchMeasurements()) ?? []
        photos = (try? repository.fetchPhotos()) ?? []
        healthLogs = (try? repository.fetchHealthLogs()) ?? []
        testicularObservations = (try? repository.fetchTesticularObservations()) ?? []
        masturbationLogs = (try? repository.fetchMasturbationLogs()) ?? []
        sexualActivityLogs = (try? repository.fetchSexualActivityLogs()) ?? []
        reminders = (try? repository.fetchReminders()) ?? []
        reports = (try? repository.fetchReports()) ?? []
    }
}
