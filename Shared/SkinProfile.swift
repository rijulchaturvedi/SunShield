import Foundation

/// Fitzpatrick skin type classification (I–VI)
/// Used to determine UV sensitivity and safe exposure thresholds.
enum FitzpatrickType: Int, Codable, CaseIterable, Identifiable {
    case typeI = 1
    case typeII = 2
    case typeIII = 3
    case typeIV = 4
    case typeV = 5
    case typeVI = 6

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .typeI:   return "Type I"
        case .typeII:  return "Type II"
        case .typeIII: return "Type III"
        case .typeIV:  return "Type IV"
        case .typeV:   return "Type V"
        case .typeVI:  return "Type VI"
        }
    }

    var description: String {
        switch self {
        case .typeI:   return "Very fair skin, always burns, never tans"
        case .typeII:  return "Fair skin, burns easily, tans minimally"
        case .typeIII: return "Medium skin, sometimes burns, tans gradually"
        case .typeIV:  return "Olive skin, rarely burns, tans well"
        case .typeV:   return "Brown skin, very rarely burns, tans deeply"
        case .typeVI:  return "Dark brown/black skin, never burns"
        }
    }

    var emoji: String {
        switch self {
        case .typeI:   return "🏻"
        case .typeII:  return "🏻"
        case .typeIII: return "🏼"
        case .typeIV:  return "🏽"
        case .typeV:   return "🏾"
        case .typeVI:  return "🏿"
        }
    }

    /// Minimal Erythemal Dose in SED (Standard Erythemal Dose) units.
    /// 1 SED = 100 J/m² of erythemally weighted UV radiation.
    /// These values represent the dose at which visible reddening begins.
    var medInSED: Double {
        switch self {
        case .typeI:   return 2.0
        case .typeII:  return 2.5
        case .typeIII: return 3.3
        case .typeIV:  return 4.5
        case .typeV:   return 6.0
        case .typeVI:  return 9.0
        }
    }

    /// Safe daily exposure limit as a fraction of MED.
    /// We use 0.6x MED as the "warning" threshold and 0.85x as the "danger" threshold.
    var warningThresholdSED: Double { medInSED * 0.6 }
    var dangerThresholdSED: Double  { medInSED * 0.85 }
}

/// Persisted user skin profile with sunscreen and medication info.
struct SkinProfile: Codable {
    var skinType: FitzpatrickType
    var currentSPF: Int?
    var isPhotosensitiveMedication: Bool
    var sunscreenAppliedAt: Date?

    /// SPF reduces effective UV dose. SPF 30 lets through ~1/30 of UVB.
    var spfFactor: Double {
        guard let spf = currentSPF, spf > 1 else { return 1.0 }
        return 1.0 / Double(spf)
    }

    /// Photosensitive medications roughly double UV sensitivity.
    var medicationFactor: Double {
        isPhotosensitiveMedication ? 2.0 : 1.0
    }

    /// Effective MED after adjusting for SPF and medication.
    var effectiveMEDInSED: Double {
        (skinType.medInSED / medicationFactor) / spfFactor
    }

    /// Sunscreen should be reapplied every 2 hours.
    var sunscreenNeedsReapplication: Bool {
        guard let appliedAt = sunscreenAppliedAt else { return false }
        return Date().timeIntervalSince(appliedAt) > 7200 // 2 hours
    }

    static let `default` = SkinProfile(
        skinType: .typeII,
        currentSPF: nil,
        isPhotosensitiveMedication: false,
        sunscreenAppliedAt: nil
    )
}
