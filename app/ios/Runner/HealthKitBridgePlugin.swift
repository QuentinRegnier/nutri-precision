import Flutter
import HealthKit

final class HealthKitBridgePlugin: NSObject, FlutterPlugin {
    private static let channelName = "com.nutriprecision/healthkit"
    private let store = HKHealthStore()

    private var writeTypes: Set<HKSampleType> {
        let ids: [HKQuantityTypeIdentifier] = [
            .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates,
            .dietarySugar, .dietaryFatTotal, .dietaryFatSaturated,
            .dietaryFiber, .dietarySodium,
            .height, .bodyMass,
        ]
        return Set(ids.compactMap { HKQuantityType.quantityType(forIdentifier: $0) })
    }

    private var readTypes: Set<HKObjectType> {
        var set: Set<HKObjectType> = []
        if let h = HKQuantityType.quantityType(forIdentifier: .height) { set.insert(h) }
        if let w = HKQuantityType.quantityType(forIdentifier: .bodyMass) { set.insert(w) }
        if let s = HKObjectType.characteristicType(forIdentifier: .biologicalSex) { set.insert(s) }
        return set
    }


    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(HealthKitBridgePlugin(), channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard HKHealthStore.isHealthDataAvailable() else {
            result(false)
            return
        }

        switch call.method {
        case "requestPermissions":
            store.requestAuthorization(toShare: writeTypes, read: readTypes) { success, error in
                DispatchQueue.main.async {
                    if let error = error {
                        result(FlutterError(code: "HK_AUTH", message: error.localizedDescription, details: nil))
                    } else {
                        result(success)
                    }
                }
            }


        case "writeNutrition":
            guard let args = call.arguments as? [String: Any],
                  let timestampMs = args["timestamp_ms"] as? Double else {
                result(FlutterError(code: "INVALID_ARGS", message: "Arguments invalides", details: nil))
                return
            }

            let date = Date(timeIntervalSince1970: timestampMs / 1000.0)
            let label = (args["label"] as? String) ?? "Repas"
            let metadata: [String: Any] = [HKMetadataKeyFoodType: label]

            let mappings: [(String, HKQuantityTypeIdentifier, HKUnit)] = [
                ("kcal", .dietaryEnergyConsumed, .kilocalorie()),
                ("proteins", .dietaryProtein, .gram()),
                ("carbs", .dietaryCarbohydrates, .gram()),
                ("sugars", .dietarySugar, .gram()),
                ("fats", .dietaryFatTotal, .gram()),
                ("saturated_fats", .dietaryFatSaturated, .gram()),
                ("fibers", .dietaryFiber, .gram()),
                ("sodium_g", .dietarySodium, .gram()),
            ]

            var samples: [HKQuantitySample] = []
            for (key, identifier, unit) in mappings {
                if let value = args[key] as? Double, value > 0,
                   let type = HKQuantityType.quantityType(forIdentifier: identifier) {
                    let quantity = HKQuantity(unit: unit, doubleValue: value)
                    samples.append(HKQuantitySample(type: type, quantity: quantity, start: date, end: date, metadata: metadata))
                }
            }

            guard !samples.isEmpty else {
                result(true)
                return
            }

            store.save(samples) { success, error in
                DispatchQueue.main.async {
                    if let error = error {
                        result(FlutterError(code: "HK_SAVE", message: error.localizedDescription, details: nil))
                    } else {
                        result(success)
                    }
                }
            }

                case "readBodyMetrics":
            readBodyMetrics(result: result)

        case "writeBodyMetrics":
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "INVALID_ARGS", message: "Arguments invalides", details: nil))
                return
            }
            writeBodyMetrics(args: args, result: result)

        default:
            result(FlutterMethodNotImplemented)
        }
    }
    
    private func readBodyMetrics(result: @escaping FlutterResult) {
        var payload: [String: Any] = [:]

        if let sexType = HKObjectType.characteristicType(forIdentifier: .biologicalSex),
           let sex = try? store.biologicalSex() {
            switch sex.biologicalSex {
            case .female: payload["sex"] = "female"
            case .male: payload["sex"] = "male"
            case .other: payload["sex"] = "other"
            default: break
            }
        }

        if let heightType = HKQuantityType.quantityType(forIdentifier: .height) {
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let q = HKSampleQuery(sampleType: heightType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                if let s = samples?.first as? HKQuantitySample {
                    // Taille en cm
                    payload["height_cm"] = s.quantity.doubleValue(for: HKUnit.meterUnit(with: .centi))
                }
                if let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
                    let wq = HKSampleQuery(sampleType: weightType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, wSamples, _ in
                        if let ws = wSamples?.first as? HKQuantitySample {
                            payload["weight_kg"] = ws.quantity.doubleValue(for: HKUnit.gramUnit(with: .kilo))
                        }
                        DispatchQueue.main.async { result(payload) }
                    }
                    self.store.execute(wq)
                } else {
                    DispatchQueue.main.async { result(payload) }
                }
            }
            store.execute(q)
        } else {
            result(payload)
        }
    }

    private func writeBodyMetrics(args: [String: Any], result: @escaping FlutterResult) {
        let now = Date()
        var samples: [HKQuantitySample] = []

        if let heightCm = args["height_cm"] as? Double, heightCm > 0,
           let hType = HKQuantityType.quantityType(forIdentifier: .height) {
            let q = HKQuantity(unit: HKUnit.meterUnit(with: .centi), doubleValue: heightCm)
            samples.append(HKQuantitySample(type: hType, quantity: q, start: now, end: now))
        }

        if let weightKg = args["weight_kg"] as? Double, weightKg > 0,
           let wType = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
            let q = HKQuantity(unit: HKUnit.gramUnit(with: .kilo), doubleValue: weightKg)
            samples.append(HKQuantitySample(type: wType, quantity: q, start: now, end: now))
        }

        guard !samples.isEmpty else {
            result(true)
            return
        }

        store.save(samples) { success, error in
            DispatchQueue.main.async {
                if let error = error {
                    result(FlutterError(code: "HK_BODY", message: error.localizedDescription, details: nil))
                } else {
                    result(success)
                }
            }
        }
    }

}

