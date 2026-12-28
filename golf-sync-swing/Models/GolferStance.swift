//
//  GolferStance.swift
//  golf-sync-swing
//
//  Camera angle shared by the framing guide, import and reference library.
//

import Foundation

enum GolferStance: String, CaseIterable, Identifiable, Hashable {
    case faceOn
    case downTheLine

    var id: String { rawValue }

    var label: String {
        switch self {
        case .faceOn: return String(localized: "Face-On", comment: "Golf stance label: face-on camera view (golfer looks toward the camera)")
        case .downTheLine: return String(localized: "Down the Line", comment: "Golf stance label: down-the-line camera view (camera looks along ball flight, golfer in profile)")
        }
    }

    var iconSystemName: String {
        switch self {
        case .faceOn: return "person.fill"
        case .downTheLine: return "figure.golf"
        }
    }

    /// Asset-catalog image name for the silhouette rendered behind the
    /// countdown digit.
    var assetName: String? {
        switch self {
        case .faceOn: return "golfer-face-on"
        case .downTheLine: return "golfer-down-the-line"
        }
    }
}
