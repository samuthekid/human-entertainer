import os

private let logger = Logger(subsystem: "com.samuapps.humanentertainer", category: "app")

/// Escreve no registo do macOS (ver README). Os agentes aparecem só pelo pid: os títulos das threads são privados.
func log(_ text: String) { logger.notice("\(text, privacy: .public)") }
