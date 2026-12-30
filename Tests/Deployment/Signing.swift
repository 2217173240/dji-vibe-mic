import Foundation

@main struct SigningFixture {
    static func main() {
        let args = CommandLine.arguments
        let old = args.count > 3 ? URL(fileURLWithPath: args[3]) : nil
        do {
            try LocalSigning.seal(URL(fileURLWithPath: args[2]), previous: old, keychain: args[1])
        } catch {
            print(error)
            exit(1)
        }
    }
}
