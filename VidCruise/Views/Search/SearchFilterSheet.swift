import SwiftUI

/// A sheet with server-side YouTube search filters for videos.
struct SearchFilterSheet: View {
    @Binding var filters: SearchFilters
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        filterGroup(title: "Sort by") {
                            ForEach(SearchOrder.allCases) { option in
                                optionRow(
                                    title: option.title,
                                    isSelected: filters.order == option
                                ) {
                                    filters.order = option
                                }
                            }
                        }

                        filterGroup(title: "Duration") {
                            ForEach(VideoDurationFilter.allCases) { option in
                                optionRow(
                                    title: option.title,
                                    isSelected: filters.duration == option
                                ) {
                                    filters.duration = option
                                }
                            }
                        }

                        filterGroup(title: "Upload date") {
                            ForEach(UploadDateFilter.allCases) { option in
                                optionRow(
                                    title: option.title,
                                    isSelected: filters.uploadDate == option
                                ) {
                                    filters.uploadDate = option
                                }
                            }
                        }

                        Text("Filters apply to video search only. Channel search always uses relevance order.")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Search filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") {
                        filters = .default
                    }
                    .disabled(filters.isDefault)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func filterGroup<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            content()
        }
    }

    private func optionRow(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body.weight(.medium))
                    .foregroundStyle(isSelected ? Theme.accent : Theme.textTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                isSelected ? Theme.accent.opacity(0.10) : Theme.surface,
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(isSelected ? Theme.accent.opacity(0.35) : Theme.separator, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
