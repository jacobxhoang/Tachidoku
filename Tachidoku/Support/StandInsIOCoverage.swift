//
//  StandInsIOCoverage.swift
//  Tachidoku
//
//  Streams, writers, zip and NIO files, sockets, threads, loggers and the
//  reflection helpers extensions reach for while fetching.
//

import Foundation
import Compression

final class NativeCoverageOutput {
    var target: UInt32
    let filePath: String?
    let appends: Bool
    var gzip: Bool
    var base64Flags: Int?
    var buffer = Data()
    var finished = false

    init(target: UInt32 = 0, filePath: String? = nil, appends: Bool = false, gzip: Bool = false) {
        self.target = target
        self.filePath = filePath
        self.appends = appends
        self.gzip = gzip
    }
}

final class NativeTextWriter {
    var targetWriter: UInt32?
    var targetOutput: UInt32?
    let filePath: String?
    let charset: String
    var buffer: String?

    init(targetWriter: UInt32? = nil, targetOutput: UInt32? = nil, filePath: String? = nil, charset: String = "UTF-8", buffer: String? = nil) {
        self.targetWriter = targetWriter
        self.targetOutput = targetOutput
        self.filePath = filePath
        self.charset = charset
        self.buffer = buffer
    }
}

final class NativeInflater {
    let nowrap: Bool
    var input = Data()
    var output = Data()
    var finished = false
    var bytesRead: Int64 = 0

    init(nowrap: Bool) {
        self.nowrap = nowrap
    }
}

final class NativeInetAddress {
    let host: String
    let address: [UInt8]

    init(host: String, address: [UInt8] = []) {
        self.host = host
        self.address = address
    }
}

final class NativeInetSocketAddress {
    let host: String
    let port: Int32
    let address: UInt32

    init(host: String, port: Int32, address: UInt32 = 0) {
        self.host = host
        self.port = port
        self.address = address
    }
}

final class NativeCoverageSocket {
    var port: Int32
    var closed = false
    var reuseAddress = false

    init(port: Int32 = 0) {
        self.port = port
    }
}

final class NativeCoverageThread {
    let runnable: UInt32
    let name: String

    init(runnable: UInt32, name: String) {
        self.runnable = runnable
        self.name = name
    }
}

final class NativeCoverageLogger {
    let name: String

    init(name: String) {
        self.name = name
    }
}

final class NativeCoveragePath {
    let path: String

    init(_ path: String) {
        self.path = path
    }
}

extension VirtualMachine {
    func installIOCoverageStandIns() {
        installOutputCoverageStandIns()
        installWriterCoverageStandIns()
        installZipCoverageStandIns()
        installNIOFileCoverageStandIns()
        installNetCoverageStandIns()
        installThreadAndLoggerCoverageStandIns()
        installReflectionCoverageStandIns()
    }

    // MARK: - Helpers

    func coverageOutputWrite(_ handle: UInt32, _ data: Data) {
        guard handle != 0 else { return }
        if let sink = payload(at: handle, as: NativeByteArrayOutputStream.self) {
            sink.data.append(data)
            return
        }
        if let sink = payload(at: handle, as: NativeSource.self) {
            sink.data.append(data)
            if let url = sink.fileURL {
                try? sink.data.write(to: url, options: .atomic)
            }
            return
        }
        if let sink = payload(at: handle, as: NativeCoverageOutput.self) {
            if sink.gzip || sink.base64Flags != nil {
                sink.buffer.append(data)
                return
            }
            if let path = sink.filePath {
                coverageAppendFile(path, data, appends: sink.appends)
            } else if sink.target != 0 {
                coverageOutputWrite(sink.target, data)
            }
            return
        }
        if let stream = payload(at: handle, as: NativePrintStream.self) {
            stream.text += String(decoding: data, as: UTF8.self)
            return
        }
        if let writer = payload(at: handle, as: NativeTextWriter.self) {
            if let buffer = writer.buffer {
                writer.buffer = buffer + String(decoding: data, as: UTF8.self)
            } else if let target = writer.targetWriter {
                coverageOutputWrite(target, data)
            } else if let output = writer.targetOutput {
                coverageOutputWrite(output, data)
            } else if let path = writer.filePath {
                coverageAppendFile(path, data, appends: true)
            }
            return
        }
    }

    private func coverageAppendFile(_ path: String, _ data: Data, appends: Bool) {
        let url = URL(fileURLWithPath: path)
        if appends {
            let existing = (try? Data(contentsOf: url)) ?? Data()
            try? (existing + data).write(to: url, options: .atomic)
        } else {
            if !FileManager.default.fileExists(atPath: path) {
                let parent = (path as NSString).deletingLastPathComponent
                if !parent.isEmpty { try? FileManager.default.createDirectory(atPath: parent, withIntermediateDirectories: true) }
            }
            try? data.write(to: url, options: .atomic)
        }
    }

    func coverageFinishOutput(_ handle: UInt32) {
        guard let sink = payload(at: handle, as: NativeCoverageOutput.self), !sink.finished else { return }
        sink.finished = true
        var data = sink.buffer
        if sink.gzip, sink.base64Flags == nil {
            data = coverageGZIPEncode(data)
        } else if let flags = sink.base64Flags {
            data = coverageAndroidBase64Encode(data, flags: flags)
        } else {
            return
        }
        if let path = sink.filePath {
            coverageAppendFile(path, data, appends: sink.appends)
        } else if sink.target != 0 {
            coverageOutputWrite(sink.target, data)
        }
    }

    private func coverageGZIPEncode(_ data: Data) -> Data {
        var output = Data([0x1f, 0x8b, 0x08, 0x00, 0, 0, 0, 0, 0, 0x03])
        output.append(coverageDeflate(data))
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc & 1) != 0 ? (0xEDB8_8320 ^ (crc >> 1)) : (crc >> 1)
            }
        }
        crc = ~crc
        let size = UInt32(truncatingIfNeeded: data.count)
        for value in [crc, size] {
            output.append(UInt8(value & 0xFF))
            output.append(UInt8((value >> 8) & 0xFF))
            output.append(UInt8((value >> 16) & 0xFF))
            output.append(UInt8((value >> 24) & 0xFF))
        }
        return output
    }

    private func coverageDeflate(_ data: Data) -> Data {
        guard !data.isEmpty else { return Data() }
        let capacity = max(data.count + data.count / 2 + 128, 4096)
        var output = [UInt8](repeating: 0, count: capacity)
        let written = data.withUnsafeBytes { raw -> Int in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_encode_buffer(&output, capacity, base, data.count, nil, COMPRESSION_ZLIB)
        }
        guard written > 0 else { return data }
        var result = Array(output.prefix(written))
        // Apple's COMPRESSION_ZLIB stream carries a two-byte header and a four-byte Adler-32.
        if result.count > 6, result[0] & 0x0F == 8 {
            let header = (Int(result[0]) << 8) | Int(result[1])
            if header % 31 == 0 {
                result = Array(result[2..<(result.count - 4)])
            }
        }
        return Data(result)
    }

    func coverageInflate(_ data: Data, nowrap: Bool) throws -> Data {
        if nowrap { return try Inflate.raw(data) }
        if data.count >= 2, data[0] == 0x1f, data[1] == 0x8b {
            return try Gzip.decompress(data)
        }
        if data.count >= 6, data[0] & 0x0F == 8 {
            let header = (Int(data[0]) << 8) | Int(data[1])
            if header % 31 == 0, let inflated = try? Inflate.raw(data.subdata(in: 2..<(data.count - 4))) {
                return inflated
            }
        }
        return try Inflate.raw(data)
    }

    func coverageAndroidBase64Encode(_ data: Data, flags: Int) -> Data {
        var text = data.base64EncodedString()
        if flags & 8 != 0 {
            text = text.replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        }
        if flags & 1 != 0 {
            while text.hasSuffix("=") { text.removeLast() }
        }
        if flags & 6 == 0, text.count > 76 {
            var wrapped: [String] = []
            var start = text.startIndex
            while start < text.endIndex {
                let end = text.index(start, offsetBy: 76, limitedBy: text.endIndex) ?? text.endIndex
                wrapped.append(String(text[start..<end]))
                start = end
            }
            text = wrapped.joined(separator: "\n")
        }
        return Data(text.utf8)
    }

    private func coverageWriterWrite(_ handle: UInt32, _ text: String) {
        guard handle != 0, let writer = payload(at: handle, as: NativeTextWriter.self) else { return }
        if writer.buffer != nil {
            writer.buffer? += text
        } else if let target = writer.targetWriter {
            coverageWriterWrite(target, text)
        } else if let output = writer.targetOutput {
            coverageOutputWrite(output, broadEncode(text, charset: writer.charset))
        } else if let path = writer.filePath {
            coverageAppendFile(path, broadEncode(text, charset: writer.charset), appends: true)
        }
    }

    private func coverageWriterText(_ handle: UInt32) -> String {
        if let writer = payload(at: handle, as: NativeTextWriter.self) {
            if let buffer = writer.buffer { return buffer }
            if let output = writer.targetOutput, let sink = payload(at: output, as: NativeByteArrayOutputStream.self) {
                return broadDecode(sink.data, charset: writer.charset)
            }
            if let target = writer.targetWriter { return coverageWriterText(target) }
        }
        if let sink = payload(at: handle, as: NativeByteArrayOutputStream.self) {
            return String(decoding: sink.data, as: UTF8.self)
        }
        return ""
    }

    private func coverageTextFromArray(_ handle: UInt32, offset: Int, count: Int) -> String {
        guard case .array(let array)? = object(at: handle) else { return "" }
        let start = min(max(offset, 0), array.words.count)
        let end = min(start + max(count, 0), array.words.count)
        let units = array.words[start..<end].map { UInt16(truncatingIfNeeded: $0) }
        return String(decoding: units, as: UTF16.self)
    }

    // MARK: - OutputStream family

    private func installOutputCoverageStandIns() {
        for owner in [
            "java.io.OutputStream", "java.io.FilterOutputStream", "java.io.BufferedOutputStream",
            "java.io.FileOutputStream", "java.io.ObjectOutputStream", "java.io.DataOutputStream",
            "java.util.zip.GZIPOutputStream",
        ] {
            register("\(owner).write(I)V") { vm, args in
                let data = Data([UInt8(truncatingIfNeeded: vm.int(args, 1))])
                if let sink = vm.payload(at: vm.handle(args, 0), as: NativeCoverageOutput.self), !sink.gzip {
                    vm.coverageOutputWrite(vm.handle(args, 0), data)
                } else if let sink = vm.payload(at: vm.handle(args, 0), as: NativeCoverageOutput.self) {
                    sink.buffer.append(data)
                } else {
                    vm.coverageOutputWrite(vm.handle(args, 0), data)
                }
                return .void
            }
            register("\(owner).write([B)V") { vm, args in
                vm.coverageOutputWrite(vm.handle(args, 0), vm.byteArrayData(vm.handle(args, 1)))
                return .void
            }
            register("\(owner).write([BII)V") { vm, args in
                guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .void }
                let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
                let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
                let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
                vm.coverageOutputWrite(vm.handle(args, 0), data)
                return .void
            }
            register("\(owner).flush()V") { vm, args in
                vm.coverageOutputWrite(vm.handle(args, 0), Data())
                return .void
            }
            register("\(owner).close()V") { vm, args in
                vm.coverageFinishOutput(vm.handle(args, 0))
                return .void
            }
        }
        register("java.io.Closeable.close()V") { _, _ in .void }
        register("java.io.FilterOutputStream.<init>(Ljava/io/OutputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FilterOutputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(target: vm.handle(args, 1))
            return .void
        }
        register("java.io.BufferedOutputStream.<init>(Ljava/io/OutputStream;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BufferedOutputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(target: vm.handle(args, 1))
            return .void
        }
        register("java.io.BufferedOutputStream.<init>(Ljava/io/OutputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BufferedOutputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(target: vm.handle(args, 1))
            return .void
        }
        for descriptor in ["(Ljava/io/File;)V", "(Ljava/lang/String;)V", "(Ljava/io/File;Z)V", "(Ljava/lang/String;Z)V"] {
            register("java.io.FileOutputStream.<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileOutputStream.<init>") }
                let first = vm.handle(args, 1)
                let path = vm.payload(at: first, as: NativeFile.self)?.path ?? vm.string(at: first) ?? ""
                let appends = descriptor.contains("Z") && vm.int(args, 2) != 0
                vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(filePath: path, appends: appends)
                return .void
            }
        }
        register("java.io.ObjectOutputStream.<init>(Ljava/io/OutputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ObjectOutputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(target: vm.handle(args, 1))
            return .void
        }
        register("java.io.ObjectOutputStream.writeObject(Ljava/lang/Object;)V") { vm, args in
            let text = vm.stringValue(of: vm.handle(args, 1))
            vm.coverageOutputWrite(vm.handle(args, 0), Data(text.utf8))
            return .void
        }
        register("java.io.ObjectOutputStream.writeInt(I)V") { vm, args in
            var value = UInt32(bitPattern: vm.int(args, 1))
            let data = Data(bytes: &value, count: 4)
            vm.coverageOutputWrite(vm.handle(args, 0), data)
            return .void
        }
        register("java.io.ObjectOutputStream.flush()V") { _, _ in .void }
        register("java.io.ObjectOutputStream.close()V") { vm, args in
            vm.coverageFinishOutput(vm.handle(args, 0))
            return .void
        }
        register("java.io.ObjectInputStream.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ObjectInputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.stream(args, 1, "ObjectInputStream.<init>")
            return .void
        }
        register("java.io.ObjectInputStream.resolveClass(Ljava/io/ObjectStreamClass;)Ljava/lang/Class;") { vm, args in
            _ = vm.handle(args, 1)
            return .object(vm.classHandle("Ljava/lang/Object;"))
        }
        register("java.io.ObjectInputStream.readObject()Ljava/lang/Object;") { vm, args in
            let source = vm.stream(args, 0, "ObjectInputStream.readObject")
            let data = source.remaining
            source.offset = source.data.count
            return .object(vm.stringHandle(String(decoding: data, as: UTF8.self)))
        }
        register("java.io.ObjectInputStream.close()V") { _, _ in .void }
        register("java.io.DataOutputStream.writeInt(I)V") { vm, args in
            var value = UInt32(bitPattern: vm.int(args, 1)).bigEndian
            vm.coverageOutputWrite(vm.handle(args, 0), Data(bytes: &value, count: 4))
            return .void
        }
        register("java.io.DataOutputStream.writeShort(I)V") { vm, args in
            var value = UInt16(truncatingIfNeeded: vm.int(args, 1)).bigEndian
            vm.coverageOutputWrite(vm.handle(args, 0), Data(bytes: &value, count: 2))
            return .void
        }
        register("java.io.DataOutputStream.writeLong(J)V") { vm, args in
            var value = UInt64(bitPattern: vm.long(args, 1)).bigEndian
            vm.coverageOutputWrite(vm.handle(args, 0), Data(bytes: &value, count: 8))
            return .void
        }
        register("java.io.DataInputStream.readInt()I") { vm, args in
            let source = vm.stream(args, 0, "DataInputStream.readInt")
            guard source.data.count - source.offset >= 4 else { return .int(0) }
            let bytes = source.data[source.offset..<(source.offset + 4)]
            source.offset += 4
            let value = bytes.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
            return .int(Int32(bitPattern: value))
        }

        // InputStreams
        for owner in ["java.io.BufferedInputStream", "java.io.FilterInputStream", "java.io.GZIPInputStream"] {
            register("\(owner).<init>(Ljava/io/InputStream;I)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                let input = vm.stream(args, 1, "\(owner).<init>").remaining
                let data: Data
                if owner == "java.io.FilterInputStream" {
                    data = input
                } else if owner == "java.io.GZIPInputStream" {
                    data = (try? vm.coverageInflate(input, nowrap: false)) ?? input
                } else {
                    data = input
                }
                vm.foreign[vm.handle(args, 0)] = NativeSource(data)
                return .void
            }
            register("\(owner).<init>(Ljava/io/InputStream;)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                let input = vm.stream(args, 1, "\(owner).<init>").remaining
                let data: Data = owner == "java.io.GZIPInputStream"
                    ? ((try? vm.coverageInflate(input, nowrap: false)) ?? input)
                    : input
                vm.foreign[vm.handle(args, 0)] = NativeSource(data)
                return .void
            }
        }
        register("java.io.ByteArrayInputStream.<init>([BII)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ByteArrayInputStream.<init>") }
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else {
                vm.foreign[vm.handle(args, 0)] = NativeSource(Data())
                return .void
            }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            vm.foreign[vm.handle(args, 0)] = NativeSource(data)
            return .void
        }
        for owner in ["java.io.InputStream", "java.io.ByteArrayInputStream", "java.io.BufferedInputStream", "java.io.FilterInputStream", "java.io.FileInputStream"] {
            register("\(owner).mark(I)V") { _, _ in .void }
            register("\(owner).reset()V") { vm, args in
                if let source = vm.payload(at: vm.handle(args, 0), as: NativeSource.self) { source.offset = 0 }
                return .void
            }
            register("\(owner).markSupported()Z") { _, _ in .int(1) }
        }
        register("java.io.FilterInputStream.close()V") { _, _ in .void }
        register("java.io.FilterInputStream.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FilterInputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSource(vm.stream(args, 1, "FilterInputStream.<init>").remaining)
            return .void
        }
        register("java.io.ByteArrayInputStream.available()I") { vm, args in
            let source = vm.stream(args, 0, "available")
            return .int(Int32(max(source.data.count - source.offset, 0)))
        }
        register("java.io.ByteArrayInputStream.read([BII)I") { vm, args in
            let source = vm.stream(args, 0, "read")
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .int(-1) }
            return vm.readInto(source, array, at: Int(vm.int(args, 2)), upTo: Int(vm.int(args, 3)))
        }
        register("java.io.ByteArrayInputStream.read([B)I") { vm, args in
            let source = vm.stream(args, 0, "read")
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .int(-1) }
            return vm.readInto(source, array, at: 0, upTo: array.words.count)
        }
        register("java.io.ByteArrayInputStream.read()I") { vm, args in
            let source = vm.stream(args, 0, "read")
            guard source.offset < source.data.count else { return .int(-1) }
            let byte = source.data[source.offset]
            source.offset += 1
            return .int(Int32(byte))
        }
    }

    // MARK: - Writer and PrintWriter family

    private func installWriterCoverageStandIns() {
        let writers = [
            "java.io.Writer", "java.io.OutputStreamWriter", "java.io.BufferedWriter",
            "java.io.StringWriter", "java.io.PrintWriter", "java.io.FileWriter",
        ]
        for owner in writers {
            register("\(owner).write(Ljava/lang/String;)V") { vm, args in
                vm.coverageWriterWrite(vm.handle(args, 0), vm.text(args, 1))
                return .void
            }
            register("\(owner).write(Ljava/lang/String;II)V") { vm, args in
                let units = Array(vm.text(args, 1).utf16)
                let offset = min(max(Int(vm.int(args, 2)), 0), units.count)
                let count = min(max(Int(vm.int(args, 3)), 0), units.count - offset)
                vm.coverageWriterWrite(vm.handle(args, 0), String(decoding: units[offset..<(offset + count)], as: UTF16.self))
                return .void
            }
            register("\(owner).write([C)V") { vm, args in
                vm.coverageWriterWrite(vm.handle(args, 0), vm.coverageTextFromArray(vm.handle(args, 1), offset: 0, count: Int.max))
                return .void
            }
            register("\(owner).write([CII)V") { vm, args in
                vm.coverageWriterWrite(vm.handle(args, 0), vm.coverageTextFromArray(vm.handle(args, 1), offset: Int(vm.int(args, 2)), count: Int(vm.int(args, 3))))
                return .void
            }
            register("\(owner).write(I)V") { vm, args in
                let unit = UInt16(truncatingIfNeeded: vm.int(args, 1))
                vm.coverageWriterWrite(vm.handle(args, 0), String(decoding: [unit], as: UTF16.self))
                return .void
            }
            register("\(owner).append(Ljava/lang/CharSequence;)Ljava/io/Writer;") { vm, args in
                vm.coverageWriterWrite(vm.handle(args, 0), vm.broadSequenceText(vm.handle(args, 1)))
                return .object(vm.handle(args, 0))
            }
            register("\(owner).append(Ljava/lang/CharSequence;)Ljava/io/PrintWriter;") { vm, args in
                vm.coverageWriterWrite(vm.handle(args, 0), vm.broadSequenceText(vm.handle(args, 1)))
                return .object(vm.handle(args, 0))
            }
            register("\(owner).append(Ljava/lang/CharSequence;)Ljava/lang/Appendable;") { vm, args in
                vm.coverageWriterWrite(vm.handle(args, 0), vm.broadSequenceText(vm.handle(args, 1)))
                return .object(vm.handle(args, 0))
            }
            register("\(owner).append(C)Ljava/io/Writer;") { vm, args in
                let unit = UInt16(truncatingIfNeeded: vm.int(args, 1))
                vm.coverageWriterWrite(vm.handle(args, 0), String(decoding: [unit], as: UTF16.self))
                return .object(vm.handle(args, 0))
            }
            register("\(owner).append(C)Ljava/io/PrintWriter;") { vm, args in
                let unit = UInt16(truncatingIfNeeded: vm.int(args, 1))
                vm.coverageWriterWrite(vm.handle(args, 0), String(decoding: [unit], as: UTF16.self))
                return .object(vm.handle(args, 0))
            }
            register("\(owner).flush()V") { _, _ in .void }
            register("\(owner).close()V") { _, _ in .void }
        }
        register("java.io.OutputStreamWriter.<init>(Ljava/io/OutputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("OutputStreamWriter.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeTextWriter(targetOutput: vm.handle(args, 1))
            return .void
        }
        for descriptor in ["(Ljava/io/OutputStream;Ljava/lang/String;)V", "(Ljava/io/OutputStream;Ljava/nio/charset/Charset;)V"] {
            register("java.io.OutputStreamWriter.<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("OutputStreamWriter.<init>") }
                let charset = descriptor.contains("String") ? vm.text(args, 2) : vm.broadCharsetName(vm.handle(args, 2))
                vm.foreign[vm.handle(args, 0)] = NativeTextWriter(targetOutput: vm.handle(args, 1), charset: charset)
                return .void
            }
        }
        for descriptor in ["(Ljava/io/Writer;)V", "(Ljava/io/Writer;I)V"] {
            register("java.io.BufferedWriter.<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BufferedWriter.<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeTextWriter(targetWriter: vm.handle(args, 1))
                return .void
            }
            register("java.io.PrintWriter.<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PrintWriter.<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeTextWriter(targetWriter: vm.handle(args, 1))
                return .void
            }
        }
        register("java.io.PrintWriter.<init>(Ljava/io/Writer;Z)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PrintWriter.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeTextWriter(targetWriter: vm.handle(args, 1))
            return .void
        }
        for descriptor in ["(Ljava/io/OutputStream;)V", "(Ljava/io/OutputStream;Z)V"] {
            register("java.io.PrintWriter.<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PrintWriter.<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeTextWriter(targetOutput: vm.handle(args, 1))
                return .void
            }
        }
        register("java.io.StringWriter.<init>()V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StringWriter.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeTextWriter(buffer: "")
            return .void
        }
        register("java.io.StringWriter.toString()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.coverageWriterText(vm.handle(args, 0))))
        }
        register("java.io.StringWriter.getBuffer()Ljava/lang/StringBuffer;") { vm, args in
            .object(vm.stringHandle(vm.coverageWriterText(vm.handle(args, 0))))
        }
        for (name, newline) in [("print", false), ("println", true)] {
            for (type, value) in [
                ("Ljava/lang/String;", { (vm: VirtualMachine, args: [UInt32]) in vm.text(args, 1) }),
                ("Ljava/lang/Object;", { (vm: VirtualMachine, args: [UInt32]) in vm.stringValue(of: vm.handle(args, 1)) }),
                ("I", { (vm: VirtualMachine, args: [UInt32]) in String(vm.int(args, 1)) }),
                ("J", { (vm: VirtualMachine, args: [UInt32]) in String(vm.long(args, 1)) }),
                ("Z", { (vm: VirtualMachine, args: [UInt32]) in vm.int(args, 1) != 0 ? "true" : "false" }),
                ("C", { (vm: VirtualMachine, args: [UInt32]) in String(UnicodeScalar(UInt16(truncatingIfNeeded: vm.int(args, 1))) ?? " ") }),
                ("D", { (vm: VirtualMachine, args: [UInt32]) in String(vm.double(args, 1)) }),
                ("F", { (vm: VirtualMachine, args: [UInt32]) in String(vm.float(args, 1)) }),
            ] as [(String, (VirtualMachine, [UInt32]) -> String)] {
                register("java.io.PrintWriter.\(name)(\(type))V") { vm, args in
                    vm.coverageWriterWrite(vm.handle(args, 0), value(vm, args) + (newline ? "\n" : ""))
                    return .void
                }
            }
        }
        register("java.io.PrintWriter.println()V") { vm, args in
            vm.coverageWriterWrite(vm.handle(args, 0), "\n")
            return .void
        }
        register("java.io.PrintWriter.print([C)V") { vm, args in
            vm.coverageWriterWrite(vm.handle(args, 0), vm.coverageTextFromArray(vm.handle(args, 1), offset: 0, count: Int.max))
            return .void
        }
        register("java.io.PrintWriter.print(Ljava/lang/CharSequence;)V") { vm, args in
            vm.coverageWriterWrite(vm.handle(args, 0), vm.broadSequenceText(vm.handle(args, 1)))
            return .void
        }
        // PrintStream constructors and output
        for descriptor in ["(Ljava/io/OutputStream;)V", "(Ljava/io/OutputStream;Z)V", "(Ljava/io/File;)V", "(Ljava/lang/String;)V"] {
            register("java.io.PrintStream.<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PrintStream.<init>") }
                vm.foreign[vm.handle(args, 0)] = NativePrintStream()
                return .void
            }
        }
        for owner in ["java.io.PrintStream", "java.io.PrintWriter"] {
            register("\(owner).printf(Ljava/lang/String;[Ljava/lang/Object;)\(owner);".replacingOccurrences(of: "java.io.PrintStream;", with: "Ljava/io/PrintStream;").replacingOccurrences(of: "java.io.PrintWriter;", with: "Ljava/io/PrintWriter;")) { vm, args in
                let format = vm.text(args, 1)
                var items: [UInt32] = []
                if case .array(let array)? = vm.object(at: vm.handle(args, 2)) { items = array.words }
                let text = vm.formatted(format, items: items)
                vm.coverageWriterWrite(vm.handle(args, 0), text)
                return .object(vm.handle(args, 0))
            }
            register("\(owner).format(Ljava/lang/String;[Ljava/lang/Object;)\(owner);".replacingOccurrences(of: "java.io.PrintStream;", with: "Ljava/io/PrintStream;").replacingOccurrences(of: "java.io.PrintWriter;", with: "Ljava/io/PrintWriter;")) { vm, args in
                let format = vm.text(args, 1)
                var items: [UInt32] = []
                if case .array(let array)? = vm.object(at: vm.handle(args, 2)) { items = array.words }
                let text = vm.formatted(format, items: items)
                vm.coverageWriterWrite(vm.handle(args, 0), text)
                return .object(vm.handle(args, 0))
            }
        }
        register("java.io.FileOutputStream.<init>(Ljava/io/File;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileOutputStream.<init>") }
            let path = vm.payload(at: vm.handle(args, 1), as: NativeFile.self)?.path ?? ""
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(filePath: path)
            return .void
        }
        register("java.io.FileWriter.<init>(Ljava/io/File;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileWriter.<init>") }
            let path = vm.payload(at: vm.handle(args, 1), as: NativeFile.self)?.path ?? ""
            vm.foreign[vm.handle(args, 0)] = NativeTextWriter(filePath: path)
            return .void
        }
        register("java.io.FileWriter.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileWriter.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeTextWriter(filePath: vm.text(args, 1))
            return .void
        }
        register("kotlin.io.WriterKt.buffered(Ljava/io/Writer;)Ljava/io/BufferedWriter;") { vm, args in
            .object(vm.allocateForeign("java.io.BufferedWriter", NativeTextWriter(targetWriter: vm.handle(args, 0))))
        }
        register("kotlin.io.WriterKt.buffered$default(Ljava/io/Writer;IILjava/lang/Object;)Ljava/io/BufferedWriter;") { vm, args in
            .object(vm.allocateForeign("java.io.BufferedWriter", NativeTextWriter(targetWriter: vm.handle(args, 0))))
        }
        register("kotlin.io.TextStreamsKt.reader(Ljava/io/InputStream;Ljava/nio/charset/Charset;)Ljava/io/InputStreamReader;") { vm, args in
            let data = vm.stream(args, 0, "reader").remaining
            return .object(vm.allocateForeign("java.io.BufferedReader", NativeReader(vm.broadDecode(data, charset: vm.broadCharsetName(vm.handle(args, 1))))))
        }
        register("java.io.BufferedReader.<init>(Ljava/io/Reader;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BufferedReader.<init>") }
            let readerHandle = vm.handle(args, 1)
            let text = vm.payload(at: readerHandle, as: NativeReader.self)?.text
                ?? vm.string(at: readerHandle)
                ?? ""
            vm.foreign[vm.handle(args, 0)] = NativeReader(text)
            return .void
        }
    }

    // MARK: - Zip and Inflater

    private func installZipCoverageStandIns() {
        let inflater = "java.util.zip.Inflater"
        register("\(inflater).<init>(Z)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Inflater.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeInflater(nowrap: vm.int(args, 1) != 0)
            return .void
        }
        register("\(inflater).<init>()V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Inflater.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeInflater(nowrap: false)
            return .void
        }
        register("\(inflater).setInput([B)V") { vm, args in
            guard let inflater = vm.payload(at: vm.handle(args, 0), as: NativeInflater.self) else { return .void }
            inflater.input = vm.byteArrayData(vm.handle(args, 1))
            return .void
        }
        register("\(inflater).setInput([BII)V") { vm, args in
            guard let inflater = vm.payload(at: vm.handle(args, 0), as: NativeInflater.self),
                  case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .void }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            inflater.input = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .void
        }
        register("\(inflater).inflate([B)I") { vm, args in
            guard let inflater = vm.payload(at: vm.handle(args, 0), as: NativeInflater.self),
                  case .array(let target)? = vm.object(at: vm.handle(args, 1)) else { return .int(0) }
            return vm.coverageInflaterRead(inflater, into: target, offset: 0, count: target.words.count)
        }
        register("\(inflater).inflate([BII)I") { vm, args in
            guard let inflater = vm.payload(at: vm.handle(args, 0), as: NativeInflater.self),
                  case .array(let target)? = vm.object(at: vm.handle(args, 1)) else { return .int(0) }
            return vm.coverageInflaterRead(inflater, into: target, offset: Int(vm.int(args, 2)), count: Int(vm.int(args, 3)))
        }
        register("\(inflater).finished()Z") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeInflater.self)?.finished == true ? 1 : 0)
        }
        register("\(inflater).needsInput()Z") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeInflater.self)?.input.isEmpty == true ? 1 : 0)
        }
        register("\(inflater).getRemaining()I") { vm, args in
            .int(Int32(vm.payload(at: vm.handle(args, 0), as: NativeInflater.self)?.input.count ?? 0))
        }
        register("\(inflater).getBytesRead()J") { vm, args in
            .long(vm.payload(at: vm.handle(args, 0), as: NativeInflater.self)?.bytesRead ?? 0)
        }
        register("\(inflater).end()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeInflater.self)?.input = Data()
            return .void
        }
        register("\(inflater).reset()V") { vm, args in
            if let inflater = vm.payload(at: vm.handle(args, 0), as: NativeInflater.self) {
                inflater.input = Data()
                inflater.output = Data()
                inflater.finished = false
            }
            return .void
        }
        for descriptor in ["(Ljava/io/OutputStream;)V", "(Ljava/io/OutputStream;)V"] {
            _ = descriptor
        }
        register("java.util.zip.GZIPOutputStream.<init>(Ljava/io/OutputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("GZIPOutputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(target: vm.handle(args, 1), gzip: true)
            return .void
        }
        register("java.util.zip.GZIPOutputStream.<init>(Ljava/io/OutputStream;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("GZIPOutputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageOutput(target: vm.handle(args, 1), gzip: true)
            return .void
        }
        register("java.util.zip.GZIPOutputStream.finish()V") { vm, args in
            vm.coverageFinishOutput(vm.handle(args, 0))
            return .void
        }
        register("java.util.zip.GZIPInputStream.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("GZIPInputStream.<init>") }
            let input = vm.stream(args, 1, "GZIPInputStream.<init>").remaining
            let output = (try? vm.coverageInflate(input, nowrap: false)) ?? input
            vm.foreign[vm.handle(args, 0)] = NativeSource(output)
            return .void
        }
        register("java.util.zip.GZIPInputStream.<init>(Ljava/io/InputStream;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("GZIPInputStream.<init>") }
            let input = vm.stream(args, 1, "GZIPInputStream.<init>").remaining
            let output = (try? vm.coverageInflate(input, nowrap: false)) ?? input
            vm.foreign[vm.handle(args, 0)] = NativeSource(output)
            return .void
        }
        for owner in ["java.util.zip.GZIPInputStream", "java.util.zip.GZIPOutputStream"] {
            register("\(owner).close()V") { vm, args in
                vm.coverageFinishOutput(vm.handle(args, 0))
                return .void
            }
        }
        register("java.util.zip.GZIPInputStream.read([BII)I") { vm, args in
            let source = vm.stream(args, 0, "GZIPInputStream.read")
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .int(-1) }
            return vm.readInto(source, array, at: Int(vm.int(args, 2)), upTo: Int(vm.int(args, 3)))
        }
    }

    private func coverageInflaterRead(_ inflater: NativeInflater, into array: HeapArray, offset: Int, count: Int) -> RuntimeValue {
        if inflater.output.isEmpty, !inflater.finished, !inflater.input.isEmpty {
            do {
                inflater.output = try coverageInflate(inflater.input, nowrap: inflater.nowrap)
            } catch {
                inflater.output = Data()
            }
            inflater.bytesRead = Int64(inflater.input.count)
            inflater.finished = true
        }
        guard !inflater.output.isEmpty else { return .int(0) }
        let start = min(max(offset, 0), array.words.count)
        let taken = min(min(max(count, 0), array.words.count - start), inflater.output.count)
        for index in 0..<taken {
            array.words[start + index] = UInt32(inflater.output[inflater.output.startIndex + index])
        }
        inflater.output = inflater.output.dropFirst(taken)
        return .int(Int32(taken))
    }

    // MARK: - java.nio.file

    private func installNIOFileCoverageStandIns() {
        let pathOwner = "java.nio.file.Path"
        let path = "Ljava/nio/file/Path;"
        let paths = "java.nio.file.Paths"
        let files = "java.nio.file.Files"

        register("\(paths).get(Ljava/lang/String;[Ljava/lang/String;)\(path)") { vm, args in
            var parts = [vm.text(args, 0)]
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                parts += array.words.map { vm.stringValue(of: $0) }
            }
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(parts.joined(separator: "/"))))
        }
        register("\(paths).get(Ljava/net/URI;)\(path)") { vm, args in
            let uri = vm.payload(at: vm.handle(args, 0), as: NativeURI.self)?.text ?? ""
            let file = URL(string: uri)?.path ?? uri
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(file)))
        }
        register("java.io.File.toPath()\(path)") { vm, args in
            let p = vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(p)))
        }
        register("\(pathOwner).toFile()Ljava/io/File;") { vm, args in
            let p = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            return .object(vm.allocateForeign("java.io.File", NativeFile(p)))
        }
        register("\(pathOwner).toString()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""))
        }
        register("\(pathOwner).resolve(Ljava/lang/String;)\(path)") { vm, args in
            let base = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            let other = vm.text(args, 1)
            let joined = other.hasPrefix("/") ? other : (base as NSString).appendingPathComponent(other)
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(joined)))
        }
        register("\(pathOwner).resolve(\(path))\(path)") { vm, args in
            let base = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            let other = vm.payload(at: vm.handle(args, 1), as: NativeCoveragePath.self)?.path ?? ""
            let joined = other.hasPrefix("/") ? other : (base as NSString).appendingPathComponent(other)
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(joined)))
        }
        register("\(pathOwner).getParent()\(path)") { vm, args in
            let p = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            let parent = (p as NSString).deletingLastPathComponent
            return .object(parent.isEmpty ? 0 : vm.allocateForeign(pathOwner, NativeCoveragePath(parent)))
        }
        register("\(pathOwner).getFileName()\(path)") { vm, args in
            let p = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            let name = (p as NSString).lastPathComponent
            return .object(name.isEmpty ? 0 : vm.allocateForeign(pathOwner, NativeCoveragePath(name)))
        }
        register("\(pathOwner).toAbsolutePath()\(path)") { vm, args in
            let p = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(URL(fileURLWithPath: p).standardizedFileURL.path)))
        }
        register("\(pathOwner).normalize()\(path)") { vm, args in
            let p = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? ""
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(URL(fileURLWithPath: p).standardizedFileURL.path)))
        }
        register("\(pathOwner).equals(Ljava/lang/Object;)Z") { vm, args in
            let left = vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path
            let right = vm.payload(at: vm.handle(args, 1), as: NativeCoveragePath.self)?.path
            return .int(left != nil && left == right ? 1 : 0)
        }
        register("\(pathOwner).hashCode()I") { vm, args in
            .int(vm.valueHash(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeCoveragePath.self)?.path ?? "")))
        }

        func pathText(_ vm: VirtualMachine, _ args: [UInt32], _ index: Int) -> String {
            vm.payload(at: vm.handle(args, index), as: NativeCoveragePath.self)?.path ?? ""
        }
        register("\(files).exists(\(path)[Ljava/nio/file/LinkOption;)Z") { vm, args in
            .int(FileManager.default.fileExists(atPath: pathText(vm, args, 0)) ? 1 : 0)
        }
        register("\(files).notExists(\(path)[Ljava/nio/file/LinkOption;)Z") { vm, args in
            .int(FileManager.default.fileExists(atPath: pathText(vm, args, 0)) ? 0 : 1)
        }
        register("\(files).isDirectory(\(path)[Ljava/nio/file/LinkOption;)Z") { vm, args in
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: pathText(vm, args, 0), isDirectory: &isDir)
            return .int(exists && isDir.boolValue ? 1 : 0)
        }
        register("\(files).isRegularFile(\(path)[Ljava/nio/file/LinkOption;)Z") { vm, args in
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: pathText(vm, args, 0), isDirectory: &isDir)
            return .int(exists && !isDir.boolValue ? 1 : 0)
        }
        register("\(files).isReadable(\(path))Z") { vm, args in
            .int(FileManager.default.isReadableFile(atPath: pathText(vm, args, 0)) ? 1 : 0)
        }
        register("\(files).isWritable(\(path))Z") { vm, args in
            .int(FileManager.default.isWritableFile(atPath: pathText(vm, args, 0)) ? 1 : 0)
        }
        register("\(files).isExecutable(\(path))Z") { vm, args in
            .int(FileManager.default.isExecutableFile(atPath: pathText(vm, args, 0)) ? 1 : 0)
        }
        register("\(files).isHidden(\(path))Z") { vm, args in
            let p = pathText(vm, args, 0)
            return .int((p as NSString).lastPathComponent.hasPrefix(".") ? 1 : 0)
        }
        register("\(files).isSymbolicLink(\(path))Z") { _, _ in .int(0) }
        register("\(files).isSameFile(\(path)\(path))Z") { vm, args in
            .int(pathText(vm, args, 0) == pathText(vm, args, 1) ? 1 : 0)
        }
        register("\(files).size(\(path))J") { vm, args in
            let attributes = try? FileManager.default.attributesOfItem(atPath: pathText(vm, args, 0))
            return .long((attributes?[.size] as? NSNumber)?.int64Value ?? 0)
        }
        register("\(files).readAllBytes(\(path))[B") { vm, args in
            let data = FileManager.default.contents(atPath: pathText(vm, args, 0)) ?? Data()
            return .object(vm.byteArray(data))
        }
        register("\(files).readAllLines(\(path)Ljava/nio/charset/Charset;)Ljava/util/List;") { vm, args in
            let data = FileManager.default.contents(atPath: pathText(vm, args, 0)) ?? Data()
            let charset = vm.handle(args, 1) == 0 ? "UTF-8" : vm.broadCharsetName(vm.handle(args, 1))
            let text = vm.broadDecode(data, charset: charset)
            return .object(vm.listHandle(text.split(separator: "\n", omittingEmptySubsequences: false).map { vm.stringHandle(String($0)) }))
        }
        register("\(files).newInputStream(\(path)[Ljava/nio/file/OpenOption;)Ljava/io/InputStream;") { vm, args in
            let data = FileManager.default.contents(atPath: pathText(vm, args, 0)) ?? Data()
            return .object(vm.allocateForeign("java.io.FileInputStream", NativeSource(data)))
        }
        register("\(files).newOutputStream(\(path)[Ljava/nio/file/OpenOption;)Ljava/io/OutputStream;") { vm, args in
            let out = vm.allocateForeign("java.io.FileOutputStream", NativeCoverageOutput(filePath: pathText(vm, args, 0)))
            return .object(out)
        }
        register("\(files).newBufferedReader(\(path)Ljava/nio/charset/Charset;)Ljava/io/BufferedReader;") { vm, args in
            let data = FileManager.default.contents(atPath: pathText(vm, args, 0)) ?? Data()
            let charset = vm.handle(args, 1) == 0 ? "UTF-8" : vm.broadCharsetName(vm.handle(args, 1))
            return .object(vm.allocateForeign("java.io.BufferedReader", NativeReader(vm.broadDecode(data, charset: charset))))
        }
        register("\(files).newBufferedWriter(\(path)Ljava/nio/charset/Charset;[Ljava/nio/file/OpenOption;)Ljava/io/BufferedWriter;") { vm, args in
            let writer = NativeTextWriter(filePath: pathText(vm, args, 0), charset: vm.handle(args, 1) == 0 ? "UTF-8" : vm.broadCharsetName(vm.handle(args, 1)))
            return .object(vm.allocateForeign("java.io.BufferedWriter", writer))
        }
        register("\(files).write(\(path)[B[Ljava/nio/file/OpenOption;)\(path)") { vm, args in
            let url = URL(fileURLWithPath: pathText(vm, args, 0))
            let data = vm.byteArrayData(vm.handle(args, 1))
            try? data.write(to: url, options: .atomic)
            return .object(vm.handle(args, 0))
        }
        register("\(files).write(\(path)Ljava/lang/Iterable;Ljava/nio/charset/Charset;[Ljava/nio/file/OpenOption;)\(path)") { vm, args in
            let url = URL(fileURLWithPath: pathText(vm, args, 0))
            let charset = vm.handle(args, 2) == 0 ? "UTF-8" : vm.broadCharsetName(vm.handle(args, 2))
            let lines = vm.broadItems(args, 1).map { vm.stringValue(of: $0) }.joined(separator: "\n")
            try? vm.broadEncode(lines, charset: charset).write(to: url, options: .atomic)
            return .object(vm.handle(args, 0))
        }
        register("\(files).delete(\(path))V") { vm, args in
            try? FileManager.default.removeItem(atPath: pathText(vm, args, 0))
            return .void
        }
        register("\(files).deleteIfExists(\(path))Z") { vm, args in
            let p = pathText(vm, args, 0)
            guard FileManager.default.fileExists(atPath: p) else { return .int(0) }
            return .int((try? FileManager.default.removeItem(atPath: p)) != nil ? 1 : 0)
        }
        register("\(files).createDirectories(\(path)[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            try? FileManager.default.createDirectory(atPath: pathText(vm, args, 0), withIntermediateDirectories: true)
            return .object(vm.handle(args, 0))
        }
        register("\(files).createDirectory(\(path)[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            try? FileManager.default.createDirectory(atPath: pathText(vm, args, 0), withIntermediateDirectories: false)
            return .object(vm.handle(args, 0))
        }
        register("\(files).createFile(\(path)[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            FileManager.default.createFile(atPath: pathText(vm, args, 0), contents: Data())
            return .object(vm.handle(args, 0))
        }
        register("\(files).copy(\(path)\(path)[Ljava/nio/file/CopyOption;)\(path)") { vm, args in
            let source = pathText(vm, args, 0)
            let destination = pathText(vm, args, 1)
            try? FileManager.default.removeItem(atPath: destination)
            try? FileManager.default.copyItem(atPath: source, toPath: destination)
            return .object(vm.handle(args, 1))
        }
        register("\(files).move(\(path)\(path)[Ljava/nio/file/CopyOption;)\(path)") { vm, args in
            let source = pathText(vm, args, 0)
            let destination = pathText(vm, args, 1)
            try? FileManager.default.moveItem(atPath: source, toPath: destination)
            return .object(vm.handle(args, 1))
        }
        register("\(files).createTempFile(Ljava/lang/String;Ljava/lang/String;[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            let prefix = vm.text(args, 0)
            let suffix = vm.text(args, 1)
            let name = "\(prefix)\(UUID().uuidString.lowercased())\(suffix)"
            let full = (NSTemporaryDirectory() as NSString).appendingPathComponent(name)
            FileManager.default.createFile(atPath: full, contents: Data())
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(full)))
        }
        register("\(files).createTempFile(\(path)Ljava/lang/String;Ljava/lang/String;[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            let directory = pathText(vm, args, 0)
            let name = "\(vm.text(args, 1))\(UUID().uuidString.lowercased())\(vm.text(args, 2))"
            let full = (directory as NSString).appendingPathComponent(name)
            FileManager.default.createFile(atPath: full, contents: Data())
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(full)))
        }
        register("\(files).createTempDirectory(Ljava/lang/String;[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            let name = "\(vm.text(args, 0))\(UUID().uuidString.lowercased())"
            let full = (NSTemporaryDirectory() as NSString).appendingPathComponent(name)
            try? FileManager.default.createDirectory(atPath: full, withIntermediateDirectories: true)
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(full)))
        }
        register("\(files).createTempDirectory(\(path)Ljava/lang/String;[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in
            let name = "\(vm.text(args, 1))\(UUID().uuidString.lowercased())"
            let full = (pathText(vm, args, 0) as NSString).appendingPathComponent(name)
            try? FileManager.default.createDirectory(atPath: full, withIntermediateDirectories: true)
            return .object(vm.allocateForeign(pathOwner, NativeCoveragePath(full)))
        }
        register("\(files).getLastModifiedTime(\(path)[Ljava/nio/file/LinkOption;)Ljava/nio/file/attribute/FileTime;") { vm, args in
            let attributes = try? FileManager.default.attributesOfItem(atPath: pathText(vm, args, 0))
            let date = attributes?[.modificationDate] as? Date ?? Date()
            return .object(vm.allocateForeign("java.nio.file.attribute.FileTime", date))
        }
        register("\(files).setLastModifiedTime(\(path)Ljava/nio/file/attribute/FileTime;)\(path)") { vm, args in
            let date = vm.payload(at: vm.handle(args, 1), as: Date.self) ?? Date()
            try? FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: pathText(vm, args, 0))
            return .object(vm.handle(args, 0))
        }
        register("\(files).getAttribute(\(path)Ljava/lang/String;[Ljava/nio/file/LinkOption;)Ljava/lang/Object;") { vm, args in
            let attributes = try? FileManager.default.attributesOfItem(atPath: pathText(vm, args, 0))
            if vm.text(args, 1) == "size" {
                return .object(vm.boxedLong((attributes?[.size] as? NSNumber)?.int64Value ?? 0))
            }
            return .object(0)
        }
        register("\(files).setAttribute(\(path)Ljava/lang/String;Ljava/lang/Object;[Ljava/nio/file/LinkOption;)\(path)") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("\(files).newDirectoryStream(\(path))Ljava/nio/file/DirectoryStream;") { vm, args in
            let children = (try? FileManager.default.contentsOfDirectory(atPath: pathText(vm, args, 0))) ?? []
            let items = children.map { vm.allocateForeign(pathOwner, NativeCoveragePath((pathText(vm, args, 0) as NSString).appendingPathComponent($0))) }
            return .object(vm.listHandle(items))
        }
        register("\(files).newDirectoryStream(\(path)Ljava/lang/String;)Ljava/nio/file/DirectoryStream;") { vm, args in
            let children = (try? FileManager.default.contentsOfDirectory(atPath: pathText(vm, args, 0))) ?? []
            let items = children.map { vm.allocateForeign(pathOwner, NativeCoveragePath((pathText(vm, args, 0) as NSString).appendingPathComponent($0))) }
            return .object(vm.listHandle(items))
        }
        register("\(files).walkFileTree(\(path)Ljava/util/Set;ILjava/nio/file/FileVisitor;)\(path)") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("\(files).getOwner(\(path)[Ljava/nio/file/LinkOption;)Ljava/nio/file/attribute/UserPrincipal;") { vm, _ in
            .object(vm.allocateForeign("java.nio.file.attribute.UserPrincipal", "user"))
        }
        register("\(files).setOwner(\(path)Ljava/nio/file/attribute/UserPrincipal;)\(path)") { vm, args in .object(vm.handle(args, 0)) }
        register("\(files).getPosixFilePermissions(\(path)[Ljava/nio/file/LinkOption;)Ljava/util/Set;") { vm, _ in
            .object(vm.listHandle([], className: "java.util.HashSet"))
        }
        register("\(files).setPosixFilePermissions(\(path)Ljava/util/Set;)\(path)") { vm, args in .object(vm.handle(args, 0)) }
        register("\(files).getFileAttributeView(\(path)Ljava/lang/Class;[Ljava/nio/file/LinkOption;)Ljava/nio/file/attribute/FileAttributeView;") { vm, args in
            .object(vm.allocateForeign("java.nio.file.attribute.FileAttributeView", vm.handle(args, 1)))
        }
        register("\(files).getFileStore(\(path))Ljava/nio/file/FileStore;") { vm, _ in
            .object(vm.allocateForeign("java.nio.file.FileStore", NativeCoveragePath(NSTemporaryDirectory())))
        }
        register("\(files).readAttributes(\(path)Ljava/lang/Class;[Ljava/nio/file/LinkOption;)Ljava/nio/file/attribute/BasicFileAttributes;") { vm, args in
            .object(vm.allocateForeign("java.nio.file.attribute.BasicFileAttributes", pathText(vm, args, 0)))
        }
        register("\(files).readAttributes(\(path)Ljava/lang/String;[Ljava/nio/file/LinkOption;)Ljava/util/Map;") { vm, args in
            let attributes = (try? FileManager.default.attributesOfItem(atPath: pathText(vm, args, 0))) ?? [:]
            let map = NativeMap()
            for (key, value) in attributes {
                map.entries[String(describing: key)] = vm.stringHandle(String(describing: value))
            }
            return .object(vm.allocateForeign("java.util.LinkedHashMap", map))
        }
        register("\(files).lines(\(path))Ljava/util/stream/Stream;") { vm, args in
            let data = FileManager.default.contents(atPath: pathText(vm, args, 0)) ?? Data()
            let text = String(decoding: data, as: UTF8.self)
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { vm.stringHandle(String($0)) }
            return .object(vm.streamHandle(lines))
        }
        register("\(files).createLink(\(path)\(path))\(path)") { vm, args in .object(vm.handle(args, 1)) }
        register("\(files).createSymbolicLink(\(path)\(path)[Ljava/nio/file/attribute/FileAttribute;)\(path)") { vm, args in .object(vm.handle(args, 1)) }
        register("\(files).readSymbolicLink(\(path))\(path)") { vm, args in .object(vm.handle(args, 0)) }
        for owner in ["java.nio.file.FileSystemException", "java.nio.file.NoSuchFileException", "java.nio.file.FileSystemLoopException"] {
            register("\(owner).<init>(Ljava/lang/String;)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
                return .void
            }
        }
        register("java.nio.file.FileSystemException.<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileSystemException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
    }

    // MARK: - java.net

    private func installNetCoverageStandIns() {
        let address = "java.net.InetAddress"
        register("\(address).getByName(Ljava/lang/String;)Ljava/net/InetAddress;") { vm, args in
            let host = vm.text(args, 0)
            return .object(vm.allocateForeign(address, NativeInetAddress(host: host)))
        }
        register("\(address).getByAddress([B)Ljava/net/InetAddress;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(0) }
            let bytes = array.words.map { UInt8(truncatingIfNeeded: $0) }
            var host: String?
            if bytes.count == 4 {
                host = "\(bytes[0]).\(bytes[1]).\(bytes[2]).\(bytes[3])"
            } else if bytes.count == 16 {
                var parts: [String] = []
                for index in stride(from: 0, to: 16, by: 2) {
                    parts.append(String(format: "%x", Int(bytes[index]) << 8 | Int(bytes[index + 1])))
                }
                host = parts.joined(separator: ":")
            }
            return .object(vm.allocateForeign(address, NativeInetAddress(host: host ?? "", address: bytes)))
        }
        register("\(address).getLocalHost()Ljava/net/InetAddress;") { vm, _ in
            .object(vm.allocateForeign(address, NativeInetAddress(host: "localhost", address: [127, 0, 0, 1])))
        }
        register("\(address).getLoopbackAddress()Ljava/net/InetAddress;") { vm, _ in
            .object(vm.allocateForeign(address, NativeInetAddress(host: "127.0.0.1", address: [127, 0, 0, 1])))
        }
        register("\(address).isAnyLocalAddress()Z") { vm, args in
            let address = vm.payload(at: vm.handle(args, 0), as: NativeInetAddress.self)?.address ?? []
            return .int(address.allSatisfy { $0 == 0 } ? 1 : 0)
        }
        register("\(address).isLoopbackAddress()Z") { vm, args in
            let address = vm.payload(at: vm.handle(args, 0), as: NativeInetAddress.self)?.address ?? []
            return .int(address.count == 4 && address[0] == 127 ? 1 : 0)
        }
        register("\(address).getHostAddress()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeInetAddress.self)?.host ?? ""))
        }
        register("\(address).getHostName()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeInetAddress.self)?.host ?? ""))
        }
        let socketAddress = "java.net.InetSocketAddress"
        register("\(socketAddress).<init>(Ljava/lang/String;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("InetSocketAddress.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeInetSocketAddress(host: vm.text(args, 1), port: vm.int(args, 2))
            return .void
        }
        register("\(socketAddress).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("InetSocketAddress.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeInetSocketAddress(host: "localhost", port: vm.int(args, 1))
            return .void
        }
        register("\(socketAddress).<init>(Ljava/net/InetAddress;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("InetSocketAddress.<init>") }
            let host = vm.payload(at: vm.handle(args, 1), as: NativeInetAddress.self)?.host ?? "localhost"
            vm.foreign[vm.handle(args, 0)] = NativeInetSocketAddress(host: host, port: vm.int(args, 2), address: vm.handle(args, 1))
            return .void
        }
        register("\(socketAddress).getPort()I") { vm, args in .int(vm.payload(at: vm.handle(args, 0), as: NativeInetSocketAddress.self)?.port ?? 0) }
        register("\(socketAddress).getHostString()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeInetSocketAddress.self)?.host ?? ""))
        }
        register("\(socketAddress).getAddress()Ljava/net/InetAddress;") { vm, args in
            let payload = vm.payload(at: vm.handle(args, 0), as: NativeInetSocketAddress.self)
            if let address = payload?.address, address != 0 { return .object(address) }
            return .object(vm.allocateForeign("java.net.InetAddress", NativeInetAddress(host: payload?.host ?? "")))
        }
        register("\(socketAddress).getHostName()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeInetSocketAddress.self)?.host ?? ""))
        }

        // ServerSocket and Socket: enough for extensions that start a local proxy.
        let server = "java.net.ServerSocket"
        register("\(server).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ServerSocket.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageSocket(port: vm.int(args, 1))
            return .void
        }
        register("\(server).<init>(IILjava/net/InetAddress;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ServerSocket.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageSocket(port: vm.int(args, 1))
            return .void
        }
        register("\(server).bind(Ljava/net/SocketAddress;)V") { vm, args in
            if let port = vm.payload(at: vm.handle(args, 1), as: NativeInetSocketAddress.self)?.port {
                vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.port = port
            }
            return .void
        }
        register("\(server).getLocalPort()I") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.port ?? 0)
        }
        register("\(server).setReuseAddress(Z)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.reuseAddress = vm.int(args, 1) != 0
            return .void
        }
        register("\(server).isClosed()Z") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.closed == true ? 1 : 0)
        }
        register("\(server).close()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.closed = true
            return .void
        }
        register("\(server).accept()Ljava/net/Socket;") { vm, args in
            .object(vm.allocateForeign("java.net.Socket", NativeCoverageSocket(port: 0)))
        }
        let socket = "java.net.Socket"
        register("\(socket).<init>(Ljava/lang/String;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Socket.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageSocket(port: vm.int(args, 2))
            return .void
        }
        register("\(socket).<init>(Ljava/net/Proxy;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Socket.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageSocket(port: 0)
            return .void
        }
        register("\(socket).<init>()V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Socket.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageSocket(port: 0)
            return .void
        }
        for owner in [socket, server] {
            register("\(owner).isClosed()Z") { vm, args in
                .int(vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.closed == true ? 1 : 0)
            }
        }
        register("\(socket).setSoTimeout(I)V") { _, _ in .void }
        register("\(socket).close()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageSocket.self)?.closed = true
            return .void
        }
        register("\(socket).getInputStream()Ljava/io/InputStream;") { vm, _ in
            .object(vm.allocateForeign("java.io.InputStream", NativeSource(Data())))
        }
        register("\(socket).getOutputStream()Ljava/io/OutputStream;") { vm, _ in
            .object(vm.allocateForeign("java.io.OutputStream", NativeByteArrayOutputStream()))
        }
        register("\(socket).getInetAddress()Ljava/net/InetAddress;") { vm, _ in
            .object(vm.allocateForeign("java.net.InetAddress", NativeInetAddress(host: "127.0.0.1", address: [127, 0, 0, 1])))
        }
        register("java.net.URLConnection.guessContentTypeFromName(Ljava/lang/String;)Ljava/lang/String;") { vm, args in
            let name = vm.text(args, 0).lowercased()
            let type: String
            switch (name as NSString).pathExtension {
            case "jpg", "jpeg": type = "image/jpeg"
            case "png": type = "image/png"
            case "webp": type = "image/webp"
            case "gif": type = "image/gif"
            case "json": type = "application/json"
            case "html", "htm": type = "text/html"
            default: type = "application/octet-stream"
            }
            return .object(vm.stringHandle(type))
        }
    }

    // MARK: - Threads and loggers

    private func installThreadAndLoggerCoverageStandIns() {
        let thread = "java.lang.Thread"
        for descriptor in ["(Ljava/lang/Runnable;)V", "(Ljava/lang/Runnable;Ljava/lang/String;)V", "(Ljava/lang/ThreadGroup;Ljava/lang/Runnable;Ljava/lang/String;J)V"] {
            register("\(thread).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Thread.<init>") }
                let runnable = vm.handle(args, 1)
                let name: String
                if descriptor.hasPrefix("(Ljava/lang/Runnable;") {
                    name = descriptor.contains("String") ? vm.text(args, 2) : "Thread"
                } else {
                    name = vm.text(args, 3)
                }
                vm.foreign[vm.handle(args, 0)] = NativeCoverageThread(runnable: runnable, name: name)
                return .void
            }
        }
        register("\(thread).start()V") { vm, args in
            if let payload = vm.payload(at: vm.handle(args, 0), as: NativeCoverageThread.self), payload.runnable != 0 {
                _ = try? vm.call(method: "run", descriptor: "()V", on: payload.runnable)
            }
            return .void
        }
        register("\(thread).setDaemon(Z)V") { _, _ in .void }
        register("\(thread).getDefaultUncaughtExceptionHandler()Ljava/lang/Thread$UncaughtExceptionHandler;") { _, _ in .object(0) }
        register("\(thread).setDefaultUncaughtExceptionHandler(Ljava/lang/Thread$UncaughtExceptionHandler;)V") { _, _ in .void }

        let logger = "java.util.logging.Logger"
        register("\(logger).getLogger(Ljava/lang/String;)Ljava/util/logging/Logger;") { vm, args in
            .object(vm.allocateForeign(logger, NativeCoverageLogger(name: vm.text(args, 0))))
        }
        register("\(logger).getLogger(Ljava/lang/String;Ljava/lang/String;)Ljava/util/logging/Logger;") { vm, args in
            .object(vm.allocateForeign(logger, NativeCoverageLogger(name: vm.text(args, 0))))
        }
        for descriptor in [
            "(Ljava/util/logging/Level;Ljava/lang/String;)V",
            "(Ljava/util/logging/Level;Ljava/lang/String;Ljava/lang/Throwable;)V",
            "(Ljava/util/logging/Level;Ljava/lang/String;[Ljava/lang/Object;)V",
        ] {
            register("\(logger).log\(descriptor)") { _, _ in .void }
        }
        for name in ["severe", "warning", "info", "fine", "finer", "finest", "config"] {
            register("\(logger).\(name)(Ljava/lang/String;)V") { _, _ in .void }
            register("\(logger).\(name)(Ljava/util/function/Supplier;)V") { _, _ in .void }
        }
        register("\(logger).setLevel(Ljava/util/logging/Level;)V") { _, _ in .void }
        register("\(logger).getLevel()Ljava/util/logging/Level;") { vm, _ in
            .object(vm.allocateForeign("java.util.logging.Level", NativeEnum("INFO", 3)))
        }
        register("\(logger).isLoggable(Ljava/util/logging/Level;)Z") { _, _ in .int(1) }
    }

    // MARK: - Reflection and class loading

    private func installReflectionCoverageStandIns() {
        register("java.lang.Class.forName(Ljava/lang/String;ZLjava/lang/ClassLoader;)Ljava/lang/Class;") { vm, args in
            .object(vm.classHandle(vm.text(args, 0)))
        }
        register("java.lang.ClassLoader.<init>(Ljava/lang/ClassLoader;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ClassLoader.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.lang.ClassLoader.getSystemClassLoader()Ljava/lang/ClassLoader;") { vm, _ in
            .object(vm.allocateForeign("java.lang.ClassLoader", NSNull()))
        }
        register("java.lang.ClassLoader.getSystemResourceAsStream(Ljava/lang/String;)Ljava/io/InputStream;") { vm, args in
            let data = vm.packageResources(vm.text(args, 0)) ?? Data()
            return .object(vm.allocateForeign("java.io.InputStream", NativeSource(data)))
        }
        register("java.lang.ClassLoader.getSystemResources(Ljava/lang/String;)Ljava/util/Enumeration;") { vm, _ in
            .object(vm.allocateForeign("java.util.Enumeration", NativeIterator([])))
        }
        register("java.lang.ClassLoader.defineClass(Ljava/lang/String;[BIILjava/security/ProtectionDomain;)Ljava/lang/Class;") { vm, args in
            .object(vm.classHandle(vm.text(args, 1)))
        }

        let modifier = "java.lang.reflect.Modifier"
        for (name, mask) in [
            ("isPublic", 0x0001), ("isPrivate", 0x0002), ("isProtected", 0x0004),
            ("isStatic", 0x0008), ("isFinal", 0x0010), ("isTransient", 0x0080),
            ("isInterface", 0x0200), ("isAbstract", 0x0400),
        ] {
            register("\(modifier).\(name)(I)Z") { vm, args in
                .int((Int(vm.int(args, 0)) & mask) != 0 ? 1 : 0)
            }
        }
        register("java.lang.reflect.Proxy.newProxyInstance(Ljava/lang/ClassLoader;[Ljava/lang/Class;Ljava/lang/reflect/InvocationHandler;)Ljava/lang/Object;") { vm, args in
            var interfaces: [String] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                interfaces = array.words.map { vm.className(ofClassHandle: $0) }
            }
            return .object(vm.allocateForeign(
                "java.lang.reflect.Proxy",
                NativeCoverageProxy(handler: vm.handle(args, 2), interfaces: interfaces)
            ))
        }
        register("java.lang.reflect.Proxy.getProxyClass(Ljava/lang/ClassLoader;[Ljava/lang/Class;)Ljava/lang/Class;") { vm, args in
            var descriptor = "Ljava/lang/reflect/Proxy;"
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)), let first = array.words.first,
               case .classObject(let d)? = vm.object(at: first) {
                descriptor = d
            }
            return .object(vm.classHandle(descriptor))
        }
        register("java.lang.reflect.Proxy.isProxyClass(Ljava/lang/Class;)Z") { _, _ in .int(0) }
        register("java.lang.reflect.AccessibleObject.trySetAccessible()Z") { _, _ in .int(1) }
        register("java.lang.reflect.Field.setAccessible(Z)V") { _, _ in .void }
        register("java.lang.reflect.Field.get(Ljava/lang/Object;)Ljava/lang/Object;") { vm, _ in .object(0) }
        register("java.lang.reflect.Field.getInt(Ljava/lang/Object;)I") { _, _ in .int(0) }
        register("java.lang.reflect.Field.getLong(Ljava/lang/Object;)J") { _, _ in .long(0) }
        register("java.lang.reflect.Field.getName()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("")) }
    }
}
