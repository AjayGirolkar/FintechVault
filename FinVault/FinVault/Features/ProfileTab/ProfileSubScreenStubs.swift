import SwiftUI

struct ProfileSubScreenStub: View {
    let title: String

    var body: some View {
        ContentUnavailableView(
            title,
            systemImage: "hammer.fill",
            description: Text("Coming in a future session")
        )
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
