//
//  UpdaterManager.swift
//  Sentry
//
//  Created by Monu Kumar on 08/12/26.
//

import AppKit
import Combine

final class UpdaterManager: ObservableObject {
    static let shared = UpdaterManager()

    func showReleases() {
        if let url = URL(string: "https://github.com/arya2004/sentry/releases") {
            NSWorkspace.shared.open(url)
        }
    }

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
