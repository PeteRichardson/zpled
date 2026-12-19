//
//  LabelPreviewView.swift
//  zpled
//
//  Created by Peter Richardson on 8/21/25.
//

import SwiftUI

struct LabelPreviewView: View {
    var label: ZPLLabel
    @Binding var autoRefreshEnabled: Bool

    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Button {
                    label.refreshLabel()
                } label: {
                    Image(systemName: "arrow.clockwise.circle.fill")
                }
                .buttonStyle(.borderless)
                .keyboardShortcut("r", modifiers: .command)
                .help("Refresh preview (⌘R)")
                
                // Options menu
                Menu {
                    Toggle(isOn: $autoRefreshEnabled) {
                        Label("Auto refresh", systemImage: autoRefreshEnabled ? "bolt.badge.clock" : "bolt.slash")
                    }
                    Divider()
                    Button("Refresh now", systemImage: "arrow.clockwise") {
                        label.refreshLabel()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            Group {
                if let labelPreview = label.previewImage {
                    Image(nsImage: labelPreview)
                        .resizable()
                        .interpolation(.none)   // keeps thermal-label “crisp”
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .scaledToFit()
                        .frame(maxWidth: label.previewSpec.pixelSize.width, maxHeight: label.previewSpec.pixelSize.height)
                        .shadow(radius: 8)
                        .overlay {
                            // Keep the old preview while the new one loads, so it does not flicker.
                            if label.isLoading { ProgressView() }
                        }
                } else {
                    Group {
                        if label.isLoading {
                            ProgressView()
                        } else if let errorMessage = label.errorMessage {
                            ContentUnavailableView("Preview failed",
                                                   systemImage: "exclamationmark.triangle",
                                                   description: Text(errorMessage))
                        } else {
                            ContentUnavailableView("No preview yet",
                                                   systemImage: "photo.on.rectangle.angled",
                                                   description: Text("Click Refresh to generate a preview of your label"))
                        }
                    }
                    .frame(height: 200)
                }
            }
            .padding()
            if label.labelCount > 1 {
                LabelPager(label: label)
            }
        }
    }
}

/// "‹ Label 2 of 3 ›" for ZPL that makes more than one label.
private struct LabelPager: View {
    var label: ZPLLabel

    var body: some View {
        HStack {
            step("Previous label", systemImage: "chevron.left", by: -1)
            Text("Label \(label.labelIndex + 1) of \(label.labelCount)")
                .monospacedDigit()
            step("Next label", systemImage: "chevron.right", by: 1)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.bottom)
    }

    private func step(_ title: String, systemImage: String, by offset: Int) -> some View {
        let target = label.labelIndex + offset
        return Button(title, systemImage: systemImage) { label.showLabel(at: target) }
            .disabled(!(0..<label.labelCount).contains(target))
    }
}

#Preview {
    let label = ZPLLabel(text: ZPLDocument.defaultText)
    LabelPreviewView(label: label, autoRefreshEnabled: .constant(true))
}

