// Runs in the unprivileged, one-shot installer, never in the listening app.
// The build sandbox and the HAL plug-in don't need access to a user identity.
import Foundation
import Security

enum LocalSigning {
    private static let label = "dji-vibe-mic Local Signing"
    private static let identifier = "local.dji-vibe-mic"

    struct Problem: Error, CustomStringConvertible {
        let description: String
        init(_ message: String) { description = "LOCAL_SIGNING: " + message }
    }

    // Don't pass key material in arguments, environment variables or files.
    // security import sizes /dev/stdin before reading. Preload the small PEM
    // into an anonymous pipe and close its writer before launching the tool.
    private static func invoke(_ tool: String, _ args: [String], input: Data? = nil) throws -> Data {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/" + tool)
        task.arguments = args
        task.environment = ["PATH": "/usr/bin:/bin", "LC_ALL": "C"]
        let output = Pipe()
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        task.standardInput = FileHandle.nullDevice
        if let input {
            guard !input.isEmpty, input.count < 8192 else { throw Problem("Invalid signing data.") }
            let pipe = Pipe()
            try pipe.fileHandleForWriting.write(contentsOf: input)
            try pipe.fileHandleForWriting.close()
            task.standardInput = pipe
        }
        try task.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else {
            throw Problem("Local signing failed (\(tool)). Unlock your login keychain and retry. Your app was not replaced.")
        }
        return data
    }

    private static func fingerprint(in keychain: String) throws -> String? {
        let result = try invoke("security", ["find-certificate", "-a", "-Z", "-c", label, keychain])
        if result.isEmpty { return nil }
        let prefix = "SHA-1 hash: "
        let hashes = String(decoding: result, as: UTF8.self).split(separator: "\n")
            .filter { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
        guard hashes.count == 1, let hash = hashes.first, hash.count == 40, hash.allSatisfy(\.isHexDigit)
        else { throw Problem("Expected exactly one \(label) certificate in your login keychain.") }
        return hash
    }

    private static func create(in keychain: String) throws {
        // Leaf only, with no CA or TLS capability. Do not install a trust rule.
        let config = """
        [req]
        distinguished_name=subject
        prompt=no
        x509_extensions=extensions
        [subject]
        CN=\(label)
        [extensions]
        basicConstraints=critical,CA:false
        keyUsage=critical,digitalSignature
        extendedKeyUsage=critical,codeSigning

        """
        var pem = try invoke("openssl", ["req", "-new", "-x509", "-newkey", "rsa:2048",
            "-nodes", "-days", "3650", "-sha256", "-config", "/dev/stdin",
            "-keyout", "/dev/stdout", "-out", "/dev/stdout"], input: Data(config.utf8))
        defer { pem.resetBytes(in: 0..<pem.count) }
        _ = try invoke("security", ["import", "/dev/stdin", "-x", "-k", keychain,
                                     "-T", "/usr/bin/codesign"], input: pem)
    }

    private static func code(_ url: URL) throws -> SecStaticCode {
        var result: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &result) == errSecSuccess, let result else {
            throw Problem("Could not inspect the application signature.")
        }
        return result
    }

    private static func signedRequirement(_ url: URL) throws -> SecRequirement? {
        let app = try code(url)
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(app, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let flags = (info as? [String: Any])?[kSecCodeInfoFlags as String] as? UInt32 else {
            throw Problem("Cannot determine the existing signing identity.")
        }
        if flags & SecCodeSignatureFlags.adhoc.rawValue != 0 { return nil }
        var requirement: SecRequirement?
        guard SecCodeCopyDesignatedRequirement(app, [], &requirement) == errSecSuccess, let requirement else {
            throw Problem("Cannot determine the existing signing requirement.")
        }
        return requirement
    }

    // Never silently replace a persistent identity, even if another account
    // is updating the same installation or the original key was deleted.
    static func seal(_ staged: URL, previous: URL?, keychain: String) throws {
        let prior = try previous.flatMap(signedRequirement)
        if try signedRequirement(staged) == nil {
            var hash = try fingerprint(in: keychain)
            if hash == nil && prior == nil {
                try create(in: keychain)
                hash = try fingerprint(in: keychain)
            }
            guard let hash else {
                throw Problem("Missing \(label). Use the original macOS account and login keychain.")
            }
            _ = try invoke("codesign", ["--force", "--sign", hash, "--keychain", keychain,
                "--timestamp=none", "--options", "runtime", "--preserve-metadata=entitlements", staged.path])
            _ = try invoke("codesign", ["--verify", "--strict", "-R=identifier \"\(identifier)\" and certificate leaf = H\"\(hash)\"", staged.path])
        }
        if let prior, SecStaticCodeCheckValidity(try code(staged), SecCSFlags(rawValue: kSecCSStrictValidate), prior) != errSecSuccess {
            throw Problem("Signing identity changed. Use the original keychain. Your app was not replaced.")
        }
    }
}
