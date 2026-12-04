import SwiftUI
import UIKit

struct MCPBridgeView: View {
    @ObservedObject var store: EditorStore
    @ObservedObject var mcp: ZREMCPServer
    @State private var selfTestOutput: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header & Server Control
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ZRE AI Bridge — Local MCP Server")
                            .font(.title3.weight(.bold))
                            .foregroundColor(ZRETheme.textPrimary)
                        Text(mcp.statusMessage)
                            .font(.caption)
                            .foregroundColor(mcp.isRunning ? ZRETheme.accentGreen : ZRETheme.textSecondary)
                    }
                    Spacer()

                    Button(mcp.isRunning ? "Stop Server" : "Start Local Server") {
                        if mcp.isRunning { mcp.stop() } else { mcp.start() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(mcp.isRunning ? ZRETheme.accentRed : ZRETheme.accentGreen)
                    .foregroundColor(mcp.isRunning ? .white : .black)
                    .cornerRadius(9)
                }
                .padding(16)
                .background(ZRETheme.panelBg)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))

                HStack(alignment: .top, spacing: 16) {
                    // Connection & Security Credentials
                    VStack(alignment: .leading, spacing: 10) {
                        Text("CONNECTION & KEYCHAIN TOKEN")
                            .font(.caption.weight(.bold))
                            .foregroundColor(ZRETheme.accentCyan)

                        LabeledContent("Transport", value: "MCP Streamable HTTP (2026-07-28 / 2025-03-26)")
                            .font(.caption)
                        LabeledContent("Endpoint", value: mcp.endpointURLString)
                            .font(.caption.monospaced())
                        LabeledContent("Availability", value: "Foreground Wi-Fi only (off by default)")
                            .font(.caption)

                        HStack {
                            Text("Bearer Token: ••••••••••\(mcp.bearerToken.suffix(6))")
                                .font(.caption.monospaced())
                            Spacer()
                            Button("Copy Token") {
                                UIPasteboard.general.string = mcp.bearerToken
                                store.showToast("Copied MCP Bearer token")
                            }
                            .font(.caption2.weight(.semibold))
                            Button("Rotate") { mcp.rotateToken() }
                                .font(.caption2.weight(.semibold))
                            Button("Revoke", role: .destructive) { mcp.revokeAndStop() }
                                .font(.caption2.weight(.semibold))
                        }

                        Divider()
                        Text("CLAUDE CODE / MCP CLIENT CONFIG")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(ZRETheme.textSecondary)

                        let configSnippet = """
                        {
                          "mcpServers": {
                            "zre-ipad": {
                              "type": "http",
                              "url": "\(mcp.endpointURLString)",
                              "headers": {
                                "Authorization": "Bearer \(mcp.bearerToken)"
                              }
                            }
                          }
                        }
                        """
                        Text(configSnippet)
                            .font(.system(size: 11, design: .monospaced))
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(ZRETheme.bgDark)
                            .cornerRadius(8)

                        HStack {
                            Button("Copy Client Config") {
                                UIPasteboard.general.string = configSnippet
                                store.showToast("Copied MCP JSON config")
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(ZRETheme.accentCyan.opacity(0.22)).foregroundColor(ZRETheme.accentCyan).cornerRadius(7)

                            Button("Run Protocol Self-Test") {
                                selfTestOutput = mcp.runSelfTest()
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(ZRETheme.accentAmber.opacity(0.22)).foregroundColor(ZRETheme.accentAmber).cornerRadius(7)
                        }

                        if !selfTestOutput.isEmpty {
                            Text(selfTestOutput)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(selfTestOutput.contains("PASSED") ? ZRETheme.accentGreen : ZRETheme.accentRed)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ZRETheme.panelBg)
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))

                    // Scopes & Audit Log
                    VStack(alignment: .leading, spacing: 12) {
                        Text("PERMISSION SCOPES (DEFAULT: READ-ONLY)")
                            .font(.caption.weight(.bold))
                            .foregroundColor(ZRETheme.accentAmber)

                        Toggle("Read Project, Scene & Logs", isOn: $mcp.permissions.allowRead).font(.caption)
                        Toggle("Edit Scene Objects & Save", isOn: $mcp.permissions.allowSceneWrite).font(.caption)
                        Toggle("Edit Track & World Weather", isOn: $mcp.permissions.allowTrackWorldWrite).font(.caption)
                        Toggle("Edit UI Maker & Blocks", isOn: $mcp.permissions.allowUIBlocksWrite).font(.caption)
                        Text("Destructive actions (delete object) always trigger an explicit confirmation alert on iPad.")
                            .font(.caption2)
                            .foregroundColor(ZRETheme.textSecondary)

                        Divider()
                        Text("AUDIT LOG (\(mcp.auditLog.count))")
                            .font(.caption.weight(.bold))
                            .foregroundColor(ZRETheme.accentCyan)

                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 4) {
                                ForEach(mcp.auditLog.reversed()) { entry in
                                    HStack(spacing: 6) {
                                        Text(entry.timestamp).foregroundColor(ZRETheme.textSecondary)
                                        Text(entry.allowed ? "ALLOW" : "DENY")
                                            .fontWeight(.bold)
                                            .foregroundColor(entry.allowed ? ZRETheme.accentGreen : ZRETheme.accentRed)
                                        Text(entry.tool).foregroundColor(ZRETheme.accentCyan)
                                        Text(entry.summary).foregroundColor(ZRETheme.textPrimary)
                                    }
                                    .font(.system(size: 11, design: .monospaced))
                                }
                            }
                        }
                        .frame(minHeight: 160, maxHeight: 240)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ZRETheme.panelBg)
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))
                }
            }
            .padding(16)
        }
        .background(ZRETheme.bgDark)
    }
}
