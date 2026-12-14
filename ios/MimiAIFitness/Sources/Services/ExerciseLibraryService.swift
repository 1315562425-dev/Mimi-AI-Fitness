import Foundation

public struct ExerciseAnalyticsSummary: Sendable {
    public var exerciseName: String
    public var bestWeightKg: Double
    public var bestVolumeSetKg: Double
    public var totalSets: Int
    public var isPlateaued: Bool
    public var progressionPoints: [(date: Date, maxWeightKg: Double, totalVolumeKg: Double)]
}

public struct TrainingOverviewStats: Sendable {
    public var weeklySessionCount: Int
    public var monthlySessionCount: Int
    public var completionRate: Double
    public var muscleGroupVolume: [MuscleGroup: Double]
    public var plateauWarnings: [String]
}

/// 动作教学库与训练计划/统计服务
public enum ExerciseLibraryService {
    public static let builtInExercises: [ExerciseDefinition] = [
        // 胸
        ExerciseDefinition(
            id: "ex_bench_barbell",
            name: "杠铃平板卧推",
            primaryMuscle: .chest,
            secondaryMuscles: [.triceps, .shoulders],
            equipment: .barbell,
            instructions: "双脚踩实地面，肩胛骨收紧下沉贴紧凳面，握距略宽于肩，下放至下胸轻触后垂直推起。",
            commonMistakes: "手肘过度外展成90度、臀部离开凳面借力、杠铃落点过高至锁骨。",
            alternativeNames: ["哑铃平板卧推", "史密斯平板卧推", "器械推胸"],
            imageSymbol: "figure.strengthtraining.traditional"
        ),
        ExerciseDefinition(
            id: "ex_incline_db_press",
            name: "上斜哑铃卧推",
            primaryMuscle: .chest,
            secondaryMuscles: [.shoulders, .triceps],
            equipment: .dumbbell,
            instructions: "凳面调至30-45度，沉肩挺胸，哑铃沿小臂垂直方向下放至胸肌上沿两侧，控制离心后推起。",
            commonMistakes: "凳角过高变成肩推、顶峰时哑铃碰撞借力。",
            alternativeNames: ["上斜杠铃卧推", "上斜器械推胸"],
            imageSymbol: "dumbbell.fill"
        ),
        ExerciseDefinition(
            id: "ex_pushup",
            name: "标准俯卧撑",
            primaryMuscle: .chest,
            secondaryMuscles: [.triceps, .abs],
            equipment: .bodyweight,
            instructions: "双手略宽于肩，核心收紧保持身体呈一条直线，屈肘下放至胸部接近地面后推起。",
            commonMistakes: "塌腰、翘臀、头部前探代偿。",
            alternativeNames: ["跪姿俯卧撑", "上斜俯卧撑"],
            imageSymbol: "figure.core.training"
        ),
        // 背
        ExerciseDefinition(
            id: "ex_lat_pulldown",
            name: "高位下拉",
            primaryMuscle: .back,
            secondaryMuscles: [.biceps, .forearms],
            equipment: .machine,
            instructions: "宽握横杆，先下沉肩胛骨再屈肘将横杆拉至锁骨上方，感受背阔肌收缩后缓慢回放。",
            commonMistakes: "身体大幅后仰借力、耸肩、只用手臂硬拉。",
            alternativeNames: ["引体向上", "单臂哑铃划船"],
            imageSymbol: "figure.rowing"
        ),
        ExerciseDefinition(
            id: "ex_barbell_row",
            name: "俯身杠铃划船",
            primaryMuscle: .back,
            secondaryMuscles: [.biceps, .forearms],
            equipment: .barbell,
            instructions: "屈髋俯身约45度，保持脊柱中立，将杠铃沿大腿拉向小腹方向，顶峰停顿1秒。",
            commonMistakes: "圆腰弯背、借助惯性猛甩。",
            alternativeNames: ["坐姿器械划船", "哑铃俯身划船"],
            imageSymbol: "figure.strengthtraining.traditional"
        ),
        // 肩
        ExerciseDefinition(
            id: "ex_db_shoulder_press",
            name: "坐姿哑铃推举",
            primaryMuscle: .shoulders,
            secondaryMuscles: [.triceps],
            equipment: .dumbbell,
            instructions: "靠背调至75-85度，核心收紧，大臂略微内收约30度，垂直向上推举至头顶上方。",
            commonMistakes: "腰椎过度反弓、哑铃下放过浅。",
            alternativeNames: ["杠铃站姿推举", "器械推肩"],
            imageSymbol: "dumbbell.fill"
        ),
        ExerciseDefinition(
            id: "ex_db_lateral_raise",
            name: "哑铃侧平举",
            primaryMuscle: .shoulders,
            secondaryMuscles: [.forearms],
            equipment: .dumbbell,
            instructions: "微屈手肘，由肩部三角肌中束发力向侧上方抬起至略低于肩高，控制下放。",
            commonMistakes: "斜方肌耸肩代偿、甩腰借力。",
            alternativeNames: ["绳索侧平举", "器械侧平举"],
            imageSymbol: "figure.arms.open"
        ),
        // 二头肌
        ExerciseDefinition(
            id: "ex_db_curl",
            name: "站姿哑铃弯举",
            primaryMuscle: .biceps,
            secondaryMuscles: [.forearms],
            equipment: .dumbbell,
            instructions: "大臂贴紧躯干两侧固定不动，前臂向上弯举至顶峰收缩，慢速下放。",
            commonMistakes: "大臂前摆借力、身体前后晃动。",
            alternativeNames: ["杠铃弯举", "牧师凳弯举"],
            imageSymbol: "dumbbell.fill"
        ),
        // 三头肌
        ExerciseDefinition(
            id: "ex_cable_pushdown",
            name: "绳索下压",
            primaryMuscle: .triceps,
            secondaryMuscles: [.forearms],
            equipment: .cable,
            instructions: "大臂固定在身体两侧，仅小臂向下伸展至手臂接近伸直，顶峰向两侧微展绳索。",
            commonMistakes: "大臂前后晃动、身体压重量下压。",
            alternativeNames: ["哑铃颈后臂屈伸", "双杠臂屈伸"],
            imageSymbol: "figure.strengthtraining.functional"
        ),
        // 前臂
        ExerciseDefinition(
            id: "ex_wrist_curl",
            name: "哑铃腕弯举",
            primaryMuscle: .forearms,
            secondaryMuscles: [],
            equipment: .dumbbell,
            instructions: "前臂平放于训练凳上，手腕伸出凳沿，仅用腕关节屈伸带动哑铃上下移动。",
            commonMistakes: "前臂抬离凳面、动作过快。",
            alternativeNames: ["农夫行走", "正握杠铃弯举"],
            imageSymbol: "hand.raised.fill"
        ),
        // 腿
        ExerciseDefinition(
            id: "ex_barbell_squat",
            name: "杠铃深蹲",
            primaryMuscle: .legs,
            secondaryMuscles: [.glutes, .abs],
            equipment: .barbell,
            instructions: "双脚与肩同宽或略宽，脚尖微外展，吸气核心绷紧，屈髋屈膝下蹲至大腿平行地面后发力蹲起。",
            commonMistakes: "膝盖内扣、蹲底眨眼圆腰、重心偏前踮脚。",
            alternativeNames: ["高脚杯深蹲", "腿举机蹬腿"],
            imageSymbol: "figure.strengthtraining.traditional"
        ),
        ExerciseDefinition(
            id: "ex_leg_press",
            name: "倒蹬机腿举",
            primaryMuscle: .legs,
            secondaryMuscles: [.glutes],
            equipment: .machine,
            instructions: "下背紧贴靠垫，双脚踩稳踏板，控制下放至膝关节约90度后推起，避免膝盖完全锁死。",
            commonMistakes: "下放过深导致骨盆卷起离开靠垫、顶峰锁死膝关节。",
            alternativeNames: ["哈克深蹲", "哑铃弓箭步"],
            imageSymbol: "figure.walk"
        ),
        // 臀
        ExerciseDefinition(
            id: "ex_hip_thrust",
            name: "杠铃臀推",
            primaryMuscle: .glutes,
            secondaryMuscles: [.legs, .abs],
            equipment: .barbell,
            instructions: "上背肩胛骨下沿靠在凳边，双脚踩实使顶峰时小腿垂直地面，臀部发力向上顶起并保持下巴微收。",
            commonMistakes: "腰椎过度反弓代偿、双脚过远或过近。",
            alternativeNames: ["臀桥", "绳索后踢"],
            imageSymbol: "figure.pilates"
        ),
        // 腹部
        ExerciseDefinition(
            id: "ex_hanging_leg_raise",
            name: "悬垂举腿 / 仰卧卷腹",
            primaryMuscle: .abs,
            secondaryMuscles: [.forearms],
            equipment: .bodyweight,
            instructions: "骨盆后倾卷动下腹抬腿，控制下放避免依靠惯性摆动。",
            commonMistakes: "只屈髋不卷腹导致髂腰肌代偿。",
            alternativeNames: ["平板支撑", "健腹轮"],
            imageSymbol: "figure.core.training"
        )
    ]

    public static func createTemplatePlan(style: WorkoutPlanStyle) -> WorkoutPlan {
        switch style {
        case .abSplit:
            return WorkoutPlan(
                name: "经典 AB 分化计划",
                style: .abSplit,
                cycleDays: 4,
                days: [
                    WorkoutDaySchedule(dayIndex: 1, title: "A日：推类（胸/肩/三头）", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_bench_barbell", exerciseName: "杠铃平板卧推", muscleGroup: .chest, equipment: .barbell, targetSets: 4, targetReps: 8, targetWeightKg: 50),
                        PlannedExerciseItem(exerciseId: "ex_db_shoulder_press", exerciseName: "坐姿哑铃推举", muscleGroup: .shoulders, equipment: .dumbbell, targetSets: 4, targetReps: 10, targetWeightKg: 15),
                        PlannedExerciseItem(exerciseId: "ex_cable_pushdown", exerciseName: "绳索下压", muscleGroup: .triceps, equipment: .cable, targetSets: 3, targetReps: 12, targetWeightKg: 20)
                    ]),
                    WorkoutDaySchedule(dayIndex: 2, title: "B日：拉与下肢（背/二头/腿）", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_barbell_squat", exerciseName: "杠铃深蹲", muscleGroup: .legs, equipment: .barbell, targetSets: 4, targetReps: 8, targetWeightKg: 60),
                        PlannedExerciseItem(exerciseId: "ex_lat_pulldown", exerciseName: "高位下拉", muscleGroup: .back, equipment: .machine, targetSets: 4, targetReps: 10, targetWeightKg: 45),
                        PlannedExerciseItem(exerciseId: "ex_db_curl", exerciseName: "站姿哑铃弯举", muscleGroup: .biceps, equipment: .dumbbell, targetSets: 3, targetReps: 12, targetWeightKg: 10)
                    ]),
                    WorkoutDaySchedule(dayIndex: 3, title: "休息恢复日", isRestDay: true)
                ]
            )
        case .upperLower:
            return WorkoutPlan(
                name: "上下肢四分化计划",
                style: .upperLower,
                cycleDays: 7,
                days: [
                    WorkoutDaySchedule(dayIndex: 1, title: "上肢力量日", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_bench_barbell", exerciseName: "杠铃平板卧推", muscleGroup: .chest, equipment: .barbell, targetSets: 4, targetReps: 8, targetWeightKg: 50),
                        PlannedExerciseItem(exerciseId: "ex_barbell_row", exerciseName: "俯身杠铃划船", muscleGroup: .back, equipment: .barbell, targetSets: 4, targetReps: 10, targetWeightKg: 45)
                    ]),
                    WorkoutDaySchedule(dayIndex: 2, title: "下肢与核心日", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_barbell_squat", exerciseName: "杠铃深蹲", muscleGroup: .legs, equipment: .barbell, targetSets: 4, targetReps: 8, targetWeightKg: 60),
                        PlannedExerciseItem(exerciseId: "ex_hip_thrust", exerciseName: "杠铃臀推", muscleGroup: .glutes, equipment: .barbell, targetSets: 3, targetReps: 12, targetWeightKg: 50),
                        PlannedExerciseItem(exerciseId: "ex_hanging_leg_raise", exerciseName: "悬垂举腿 / 仰卧卷腹", muscleGroup: .abs, equipment: .bodyweight, targetSets: 3, targetReps: 15, targetWeightKg: 0)
                    ]),
                    WorkoutDaySchedule(dayIndex: 3, title: "主动恢复/休息日", isRestDay: true)
                ]
            )
        case .recomp:
            return WorkoutPlan(
                name: "科学增肌减脂三分化",
                style: .recomp,
                cycleDays: 7,
                days: [
                    WorkoutDaySchedule(dayIndex: 1, title: "胸与三头", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_incline_db_press", exerciseName: "上斜哑铃卧推", muscleGroup: .chest, equipment: .dumbbell, targetSets: 4, targetReps: 10, targetWeightKg: 17.5),
                        PlannedExerciseItem(exerciseId: "ex_cable_pushdown", exerciseName: "绳索下压", muscleGroup: .triceps, equipment: .cable, targetSets: 3, targetReps: 12, targetWeightKg: 20)
                    ]),
                    WorkoutDaySchedule(dayIndex: 2, title: "背与二头", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_lat_pulldown", exerciseName: "高位下拉", muscleGroup: .back, equipment: .machine, targetSets: 4, targetReps: 10, targetWeightKg: 45),
                        PlannedExerciseItem(exerciseId: "ex_db_curl", exerciseName: "站姿哑铃弯举", muscleGroup: .biceps, equipment: .dumbbell, targetSets: 3, targetReps: 12, targetWeightKg: 10)
                    ]),
                    WorkoutDaySchedule(dayIndex: 3, title: "腿臀与核心", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_leg_press", exerciseName: "倒蹬机腿举", muscleGroup: .legs, equipment: .machine, targetSets: 4, targetReps: 12, targetWeightKg: 80),
                        PlannedExerciseItem(exerciseId: "ex_hip_thrust", exerciseName: "杠铃臀推", muscleGroup: .glutes, equipment: .barbell, targetSets: 3, targetReps: 12, targetWeightKg: 50)
                    ]),
                    WorkoutDaySchedule(dayIndex: 4, title: "休息恢复日", isRestDay: true)
                ]
            )
        case .fullBody, .custom:
            return WorkoutPlan(
                name: style == .fullBody ? "高效全身训练计划" : "自定义训练计划",
                style: style,
                cycleDays: 7,
                days: [
                    WorkoutDaySchedule(dayIndex: 1, title: "全身复合训练 A", exercises: [
                        PlannedExerciseItem(exerciseId: "ex_barbell_squat", exerciseName: "杠铃深蹲", muscleGroup: .legs, equipment: .barbell, targetSets: 4, targetReps: 8, targetWeightKg: 55),
                        PlannedExerciseItem(exerciseId: "ex_pushup", exerciseName: "标准俯卧撑", muscleGroup: .chest, equipment: .bodyweight, targetSets: 4, targetReps: 15, targetWeightKg: 0),
                        PlannedExerciseItem(exerciseId: "ex_lat_pulldown", exerciseName: "高位下拉", muscleGroup: .back, equipment: .machine, targetSets: 4, targetReps: 10, targetWeightKg: 40)
                    ]),
                    WorkoutDaySchedule(dayIndex: 2, title: "休息日", isRestDay: true)
                ]
            )
        }
    }

    public static func analyzeExercise(_ exerciseName: String, sessions: [WorkoutSession]) -> ExerciseAnalyticsSummary {
        var bestWeight = 0.0
        var bestSetVol = 0.0
        var totalSets = 0
        var points: [(date: Date, maxWeightKg: Double, totalVolumeKg: Double)] = []

        for session in sessions.sorted(by: { $0.startedAt < $1.startedAt }) {
            let matchingSets = session.sets.filter { $0.exerciseName == exerciseName }
            guard !matchingSets.isEmpty else { continue }
            totalSets += matchingSets.count
            let maxW = matchingSets.map(\.weightKg).max() ?? 0
            let maxV = matchingSets.map(\.volumeKg).max() ?? 0
            let sumV = matchingSets.reduce(0) { $0 + $1.volumeKg }
            bestWeight = max(bestWeight, maxW)
            bestSetVol = max(bestSetVol, maxV)
            points.append((date: session.startedAt, maxWeightKg: maxW, totalVolumeKg: sumV))
        }

        // 停滞判定：最近 3 次同动作最大重量与总容量均未上升
        let isPlateaued: Bool = {
            guard points.count >= 3 else { return false }
            let recent = points.suffix(3)
            let weights = recent.map(\.maxWeightKg)
            let vols = recent.map(\.totalVolumeKg)
            return (weights.max() ?? 0) <= (weights.first ?? 0) && (vols.last ?? 0) <= (vols.first ?? 0)
        }()

        return ExerciseAnalyticsSummary(
            exerciseName: exerciseName,
            bestWeightKg: bestWeight,
            bestVolumeSetKg: bestSetVol,
            totalSets: totalSets,
            isPlateaued: isPlateaued,
            progressionPoints: points
        )
    }

    public static func computeOverview(sessions: [WorkoutSession], plans: [WorkoutPlan]) -> TrainingOverviewStats {
        let now = Date()
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: now) ?? now
        let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: now) ?? now

        let completed = sessions.filter(\.isCompleted)
        let weekly = completed.filter { $0.startedAt >= weekAgo }.count
        let monthly = completed.filter { $0.startedAt >= monthAgo }.count
        let rate = sessions.isEmpty ? 0.0 : Double(completed.count) / Double(sessions.count)

        var volumeByMuscle: [MuscleGroup: Double] = [:]
        var exerciseNames = Set<String>()
        for session in completed {
            for set in session.sets {
                volumeByMuscle[set.muscleGroup, default: 0] += set.volumeKg
                exerciseNames.insert(set.exerciseName)
            }
        }

        var plateaus: [String] = []
        for name in exerciseNames {
            let summary = analyzeExercise(name, sessions: completed)
            if summary.isPlateaued {
                plateaus.append("\(name) 已连续3次未突破重量或容量")
            }
        }

        return TrainingOverviewStats(
            weeklySessionCount: weekly,
            monthlySessionCount: monthly,
            completionRate: rate,
            muscleGroupVolume: volumeByMuscle,
            plateauWarnings: plateaus
        )
    }
}
