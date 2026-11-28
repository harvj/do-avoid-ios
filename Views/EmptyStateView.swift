//
//  EmptyStateView.swift
//  DoAvoid
//
//  Created by Jim Harvey on 2/19/26.
//

import SwiftUI

struct EmptyStateView: View {
    var filter: FieldFilter = .all

    private var heading: String {
        switch filter {
        case .all: return "Do / Avoid"
        case .dos: return "DO"
        case .avoids: return "AVOID"
        }
    }

    private var message: String {
        switch filter {
        case .all: return "Nothing here yet."
        case .dos: return "Nothing to do yet."
        case .avoids: return "Nothing to avoid yet."
        }
    }

    var body: some View {
        VStack(spacing: 16) {

            Text(heading)
                .font(.title2)
                .fontWeight(.medium)
                .foregroundColor(.secondary)

            Text(message)
                .font(.body)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }
}

#Preview {
    EmptyStateView()
}
