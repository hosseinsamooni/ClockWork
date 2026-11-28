import ClockWorkCore
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
do {
    let output = try ClockWorkCLI.run(arguments: args)
    if !output.isEmpty {
        print(output)
    }
} catch {
    let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    FileHandle.standardError.write(Data("Error: \(message)\n".utf8))
    exit(1)
}
