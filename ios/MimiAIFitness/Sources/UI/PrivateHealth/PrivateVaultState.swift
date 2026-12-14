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

    public func reloadDecryptedData() {
        hasPasscode = false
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
