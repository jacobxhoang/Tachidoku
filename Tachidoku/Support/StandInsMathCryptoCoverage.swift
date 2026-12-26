//
//  StandInsMathCryptoCoverage.swift
//  Tachidoku
//
//  BigDecimal and BigInteger as extensions use them, AES and AES-GCM
//  ciphers, Android Base64 streams, normalization and the key helpers around
//  signed API requests.
//

import Foundation
import CryptoKit
import CommonCrypto

final class NativeCipher {
    let transformation: String
    var mode: Int32 = 1
    var key = Data()
    var iv = Data()
    var tagLength = 128
    var buffer = Data()

    init(transformation: String) {
        self.transformation = transformation
    }

    var parts: [String] {
        transformation.uppercased().split(separator: "/").map(String.init)
    }
}

final class NativeIvSpec {
    let iv: Data

    init(_ iv: Data) {
        self.iv = iv
    }
}

final class NativeGCMSpec {
    let tagLength: Int32
    let iv: Data

    init(_ tagLength: Int32, _ iv: Data) {
        self.tagLength = tagLength
        self.iv = iv
    }
}

final class NativeECPoint {
    let x: NativeBigInteger?
    let y: NativeBigInteger?

    init(x: NativeBigInteger?, y: NativeBigInteger?) {
        self.x = x
        self.y = y
    }
}

final class NativeKeyPair {
    let privateKey: UInt32
    let publicKey: UInt32

    init(privateKey: UInt32, publicKey: UInt32) {
        self.privateKey = privateKey
        self.publicKey = publicKey
    }
}

final class NativeCoverageSigner {
    let algorithm: String
    var data = Data()
    var privateKey: P256.Signing.PrivateKey?
    var publicKey: P256.Signing.PublicKey?

    init(_ algorithm: String) {
        self.algorithm = algorithm
    }
}

extension VirtualMachine {
    func installMathCryptoCoverageStandIns() {
        installDecimalCoverageStandIns()
        installCipherCoverageStandIns()
        installBase64CoverageStandIns()
        installSecurityCoverageStandIns()
        installNormalizerCoverageStandIns()
    }

    // MARK: - BigDecimal and BigInteger

    private func coverageDecimal(_ text: String) -> NativeDecimal {
        NativeDecimal(text.isEmpty ? "0" : text)
    }

    private func coverageDecimalText(from value: NativeDecimal) -> String {
        let trimmed = value.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains(".") || trimmed.lowercased().contains("e") {
            return NSDecimalNumber(decimal: value.value).stringValue
        }
        return trimmed
    }

    private func coverageScaledDecimal(_ source: String, scale: Int32) -> String {
        let text = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "0" }
        let negative = text.hasPrefix("-")
        var digits = negative ? String(text.dropFirst()) : text
        var exponent = 0
        if let eIndex = digits.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            let exponentText = String(digits[digits.index(after: eIndex)...])
            digits = String(digits[..<eIndex])
            exponent = Int(exponentText) ?? 0
        }
        let scaleAdjustment = Int(scale)
        let effective = exponent - scaleAdjustment
        if let dot = digits.firstIndex(of: ".") {
            let fraction = digits.distance(from: dot, to: digits.endIndex) - 1
            digits.remove(at: dot)
            let newFraction = fraction - effective
            if newFraction >= 0 {
                if newFraction > 0 {
                    while digits.count <= newFraction { digits = "0" + digits }
                    let cut = digits.index(digits.endIndex, offsetBy: -newFraction)
                    digits.insert(".", at: cut)
                }
            } else {
                digits += String(repeating: "0", count: -newFraction)
            }
        } else if effective > 0 {
            if digits.count > effective {
                let cut = digits.index(digits.endIndex, offsetBy: -effective)
                digits.insert(".", at: cut)
            } else {
                digits = "0." + String(repeating: "0", count: effective - digits.count) + digits
            }
        } else if effective < 0 {
            digits += String(repeating: "0", count: -effective)
        }
        if digits.hasPrefix(".") { digits = "0" + digits }
        return (negative ? "-" : "") + digits
    }

    private func coverageBigIntegerText(_ handle: UInt32) -> String {
        payload(at: handle, as: NativeBigInteger.self)?.text(radix: 10) ?? "0"
    }

    private func installDecimalCoverageStandIns() {
        let decimal = "java.math.BigDecimal"
        Self.librarySupertypes[decimal] = ["java.lang.Number", "java.lang.Comparable", "java.io.Serializable"]

        register("\(decimal).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeDecimal(String(vm.int(args, 1)))
            return .void
        }
        register("\(decimal).<init>(J)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeDecimal(String(vm.long(args, 1)))
            return .void
        }
        register("\(decimal).<init>(D)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(String(vm.double(args, 1)))
            return .void
        }
        register("\(decimal).<init>(F)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(String(vm.float(args, 1)))
            return .void
        }
        register("\(decimal).<init>(Ljava/math/BigInteger;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(vm.coverageBigIntegerText(vm.handle(args, 1)))
            return .void
        }
        register("\(decimal).<init>(Ljava/math/BigInteger;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            let text = vm.coverageScaledDecimal(vm.coverageBigIntegerText(vm.handle(args, 1)), scale: vm.int(args, 2))
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(text)
            return .void
        }
        register("\(decimal).<init>(Ljava/math/BigInteger;Ljava/math/MathContext;)V") { vm, args in
            let text = vm.coverageBigIntegerText(vm.handle(args, 1))
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(text)
            return .void
        }
        register("\(decimal).<init>(Ljava/math/BigInteger;ILjava/math/MathContext;)V") { vm, args in
            let text = vm.coverageScaledDecimal(vm.coverageBigIntegerText(vm.handle(args, 1)), scale: vm.int(args, 2))
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(text)
            return .void
        }
        for descriptor in ["(Ljava/lang/String;Ljava/math/MathContext;)V", "(ILjava/math/MathContext;)V", "(JLjava/math/MathContext;)V", "(DLjava/math/MathContext;)V"] {
        register("\(decimal).<init>\(descriptor)") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigDecimal.<init>") }
            let text: String
            if descriptor.hasPrefix("(I") {
                text = String(vm.int(args, 1))
            } else if descriptor.hasPrefix("(J") {
                text = String(vm.long(args, 1))
            } else if descriptor.hasPrefix("(D") {
                text = String(vm.double(args, 1))
            } else {
                text = vm.text(args, 1)
            }
            vm.foreign[vm.handle(args, 0)] = vm.coverageDecimal(text)
            return .void
        }
        }
        register("\(decimal).valueOf(J)Ljava/math/BigDecimal;") { vm, args in
            .object(vm.allocateForeign(decimal, NativeDecimal(String(vm.long(args, 0)))))
        }
        register("\(decimal).valueOf(JI)Ljava/math/BigDecimal;") { vm, args in
            let text = vm.coverageScaledDecimal(String(vm.long(args, 0)), scale: vm.int(args, 2) == 0 ? 0 : -vm.int(args, 2))
            return .object(vm.allocateForeign(decimal, NativeDecimal(text)))
        }
        register("\(decimal).valueOf(D)Ljava/math/BigDecimal;") { vm, args in
            .object(vm.allocateForeign(decimal, NativeDecimal(String(vm.double(args, 0)))))
        }
        register("\(decimal).negate()Ljava/math/BigDecimal;") { vm, args in
            let value = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            return .object(vm.allocateForeign(decimal, NativeDecimal(-value)))
        }
        register("\(decimal).abs()Ljava/math/BigDecimal;") { vm, args in
            let value = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            return .object(vm.allocateForeign(decimal, NativeDecimal(value < 0 ? -value : value)))
        }
        register("\(decimal).pow(I)Ljava/math/BigDecimal;") { vm, args in
            let base = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            let exponent = Int(vm.int(args, 1))
            if exponent < 0 || exponent > 9999 { return .object(vm.handle(args, 0)) }
            var result: Decimal = 1
            for _ in 0..<exponent { result *= base }
            return .object(vm.allocateForeign(decimal, NativeDecimal(result)))
        }
        register("\(decimal).toBigInteger()Ljava/math/BigInteger;") { vm, args in
            let value = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            let text = String(NSDecimalNumber(decimal: value).int64Value)
            return .object(vm.allocateForeign("java.math.BigInteger", NativeBigInteger(text: text) ?? NativeBigInteger()))
        }
        register("\(decimal).toBigIntegerExact()Ljava/math/BigInteger;") { vm, args in
            let value = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            let number = NSDecimalNumber(decimal: value)
            return .object(vm.allocateForeign("java.math.BigInteger", NativeBigInteger(text: String(number.int64Value)) ?? NativeBigInteger()))
        }
        register("\(decimal).scale()I") { vm, args in
            let text = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.text ?? "0"
            if let dot = text.firstIndex(of: ".") {
                return .int(Int32(text.distance(from: text.index(after: dot), to: text.endIndex)))
            }
            return .int(0)
        }
        register("\(decimal).precision()I") { vm, args in
            let text = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.text ?? "0"
            let digits = text.filter { $0.isNumber }
            return .int(Int32(max(digits.count, 1)))
        }
        register("\(decimal).unscaledValue()Ljava/math/BigInteger;") { vm, args in
            let text = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.text ?? "0"
            let digits = text.filter { $0.isNumber || $0 == "-" }
            return .object(vm.allocateForeign("java.math.BigInteger", NativeBigInteger(text: digits.isEmpty ? "0" : digits) ?? NativeBigInteger()))
        }
        register("\(decimal).equals(Ljava/lang/Object;)Z") { vm, args in
            let left = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value
            let right = vm.payload(at: vm.handle(args, 1), as: NativeDecimal.self)?.value
            return .int(left != nil && left == right ? 1 : 0)
        }
        register("\(decimal).hashCode()I") { vm, args in
            let text = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.text ?? "0"
            return .int(vm.valueHash(vm.stringHandle(text)))
        }
        for descriptor in [
            "(Ljava/math/BigDecimal;ILjava/math/RoundingMode;)Ljava/math/BigDecimal;",
            "(Ljava/math/BigDecimal;Ljava/math/RoundingMode;)Ljava/math/BigDecimal;",
            "(Ljava/math/BigDecimal;Ljava/math/MathContext;)Ljava/math/BigDecimal;",
        ] {
            register("\(decimal).divide\(descriptor)") { vm, args in
                let left = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
                let right = vm.payload(at: vm.handle(args, 1), as: NativeDecimal.self)?.value ?? 0
                guard right != 0 else { throw InterpreterError.javaException("ArithmeticException: Division by zero") }
                return .object(vm.allocateForeign(decimal, NativeDecimal(left / right)))
            }
        }
        for name in ["max", "min"] {
            register("\(decimal).\(name)(Ljava/math/BigDecimal;)Ljava/math/BigDecimal;") { vm, args in
                let left = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
                let right = vm.payload(at: vm.handle(args, 1), as: NativeDecimal.self)?.value ?? 0
                let chosen = name == "max" ? max(left, right) : min(left, right)
                return .object(vm.allocateForeign(decimal, NativeDecimal(chosen)))
            }
        }
        register("\(decimal).remainder(Ljava/math/BigDecimal;)Ljava/math/BigDecimal;") { vm, args in
            let left = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            let right = vm.payload(at: vm.handle(args, 1), as: NativeDecimal.self)?.value ?? 0
            guard right != 0 else { throw InterpreterError.javaException("ArithmeticException: Division by zero") }
            var quotient = left / right
            var rounded = Decimal()
            NSDecimalRound(&rounded, &quotient, 0, .down)
            return .object(vm.allocateForeign(decimal, NativeDecimal(left - rounded * right)))
        }
        for name in ["add", "subtract", "multiply"] {
            register("\(decimal).\(name)(Ljava/math/BigDecimal;Ljava/math/MathContext;)Ljava/math/BigDecimal;") { vm, args in
                let left = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
                let right = vm.payload(at: vm.handle(args, 1), as: NativeDecimal.self)?.value ?? 0
                let result: Decimal
                switch name {
                case "add": result = left + right
                case "subtract": result = left - right
                default: result = left * right
                }
                return .object(vm.allocateForeign(decimal, NativeDecimal(result)))
            }
        }
        register("\(decimal).movePointLeft(I)Ljava/math/BigDecimal;") { vm, args in
            let text = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.text ?? "0"
            return .object(vm.allocateForeign(decimal, NativeDecimal(vm.coverageScaledDecimal(text, scale: vm.int(args, 1)))))
        }
        register("\(decimal).movePointRight(I)Ljava/math/BigDecimal;") { vm, args in
            let text = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.text ?? "0"
            return .object(vm.allocateForeign(decimal, NativeDecimal(vm.coverageScaledDecimal(text, scale: -vm.int(args, 1)))))
        }
        register("\(decimal).floatValue()F") { vm, args in
            let value = vm.payload(at: vm.handle(args, 0), as: NativeDecimal.self)?.value ?? 0
            return .float(Float(NSDecimalNumber(decimal: value).doubleValue))
        }

        // BigInteger methods whose registered descriptors used the dotted class name.
        let integer = "java.math.BigInteger"
        func operand(_ vm: VirtualMachine, _ args: [UInt32], _ index: Int) -> NativeBigInteger? {
            vm.payload(at: vm.handle(args, index), as: NativeBigInteger.self)
        }
        register("\(integer).<init>(I[B)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BigInteger.<init>") }
            let sign = vm.int(args, 1)
            var bytes: [UInt8] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 2)) {
                bytes = array.words.map { UInt8(truncatingIfNeeded: $0) }
            }
            var magnitude: [UInt8] = [0]
            magnitude.append(contentsOf: bytes)
            var value = NativeBigInteger(bytes: magnitude) ?? NativeBigInteger()
            if sign < 0 { value = value.negated() }
            vm.foreign[vm.handle(args, 0)] = value
            return .void
        }
        register("\(integer).valueOf(J)Ljava/math/BigInteger;") { vm, args in
            .object(vm.allocateForeign(integer, NativeBigInteger(vm.long(args, 0))))
        }
        for (name, operation) in [
            ("add", { (l: NativeBigInteger, r: NativeBigInteger) in l.add(r) }),
            ("subtract", { (l: NativeBigInteger, r: NativeBigInteger) in l.subtract(r) }),
            ("multiply", { (l: NativeBigInteger, r: NativeBigInteger) in l.multiply(r) }),
            ("gcd", { (l: NativeBigInteger, r: NativeBigInteger) in l.gcd(r) }),
            ("max", { (l: NativeBigInteger, r: NativeBigInteger) in l.compare(r) >= 0 ? l : r }),
            ("min", { (l: NativeBigInteger, r: NativeBigInteger) in l.compare(r) <= 0 ? l : r }),
            ("and", { (l: NativeBigInteger, r: NativeBigInteger) in l.and(r) }),
            ("or", { (l: NativeBigInteger, r: NativeBigInteger) in l.or(r) }),
            ("xor", { (l: NativeBigInteger, r: NativeBigInteger) in l.xor(r) }),
        ] {
            register("\(integer).\(name)(Ljava/math/BigInteger;)Ljava/math/BigInteger;") { vm, args in
                guard let left = operand(vm, args, 0), let right = operand(vm, args, 1) else {
                    throw InterpreterError.malformed("BigInteger.\(name)")
                }
                return .object(vm.allocateForeign(integer, operation(left, right)))
            }
        }
        for (name, remainder) in [("divide", false), ("remainder", true), ("mod", true)] {
            register("\(integer).\(name)(Ljava/math/BigInteger;)Ljava/math/BigInteger;") { vm, args in
                guard let left = operand(vm, args, 0), let right = operand(vm, args, 1) else {
                    throw InterpreterError.malformed("BigInteger.\(name)")
                }
                let (quotient, rest) = try left.divideAndRemainder(right)
                if name == "mod" {
                    var value = rest
                    if value.sign < 0 { value = value.add(right.abs()) }
                    return .object(vm.allocateForeign(integer, value))
                }
                return .object(vm.allocateForeign(integer, remainder ? rest : quotient))
            }
        }
        register("\(integer).divideAndRemainder(Ljava/math/BigInteger;)[Ljava/math/BigInteger;") { vm, args in
            guard let left = operand(vm, args, 0), let right = operand(vm, args, 1) else {
                throw InterpreterError.malformed("BigInteger.divideAndRemainder")
            }
            let (quotient, rest) = try left.divideAndRemainder(right)
            let words = [vm.allocateForeign(integer, quotient), vm.allocateForeign(integer, rest)]
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/math/BigInteger;", words: words))))
        }
        register("\(integer).abs()Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { throw InterpreterError.malformed("BigInteger.abs") }
            return .object(vm.allocateForeign(integer, value.abs()))
        }
        register("\(integer).negate()Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { throw InterpreterError.malformed("BigInteger.negate") }
            return .object(vm.allocateForeign(integer, value.negated()))
        }
        register("\(integer).not()Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { throw InterpreterError.malformed("BigInteger.not") }
            return .object(vm.allocateForeign(integer, value.not()))
        }
        register("\(integer).pow(I)Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { throw InterpreterError.malformed("BigInteger.pow") }
            return .object(vm.allocateForeign(integer, value.power(Int(vm.int(args, 1)))))
        }
        register("\(integer).compareTo(Ljava/math/BigInteger;)I") { vm, args in
            guard let left = operand(vm, args, 0), let right = operand(vm, args, 1) else { return .int(0) }
            return .int(Int32(left.compare(right)))
        }
        register("\(integer).shiftLeft(I)Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { return .object(0) }
            return .object(vm.allocateForeign(integer, value.shiftedLeft(Int(vm.int(args, 1)))))
        }
        register("\(integer).shiftRight(I)Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { return .object(0) }
            return .object(vm.allocateForeign(integer, value.shiftedRight(Int(vm.int(args, 1)))))
        }
        register("\(integer).testBit(I)Z") { vm, args in
            .int(operand(vm, args, 0)?.testBit(Int(vm.int(args, 1))) == true ? 1 : 0)
        }
        register("\(integer).setBit(I)Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { return .object(0) }
            return .object(vm.allocateForeign(integer, value.withBit(Int(vm.int(args, 1)), true)))
        }
        register("\(integer).clearBit(I)Ljava/math/BigInteger;") { vm, args in
            guard let value = operand(vm, args, 0) else { return .object(0) }
            return .object(vm.allocateForeign(integer, value.withBit(Int(vm.int(args, 1)), false)))
        }
        register("\(integer).bitCount()I") { vm, args in .int(Int32(operand(vm, args, 0)?.bitCount ?? 0)) }
        register("\(integer).bitLength()I") { vm, args in .int(Int32(operand(vm, args, 0)?.bitLength ?? 0)) }
        register("\(integer).toByteArray()[B") { vm, args in
            let bytes = operand(vm, args, 0)?.bytes() ?? [0]
            return .object(vm.byteArray(Data(bytes)))
        }
        register("\(integer).intValue()I") { vm, args in .int(operand(vm, args, 0)?.intValue() ?? 0) }
        register("\(integer).longValue()J") { vm, args in .long(operand(vm, args, 0)?.longValue() ?? 0) }
        register("\(integer).floatValue()F") { vm, args in .float(Float(operand(vm, args, 0)?.doubleValue() ?? 0)) }
    }

    // MARK: - javax.crypto.Cipher

    private func coverageCipherKey(_ handle: UInt32) -> Data? {
        if let key = payload(at: handle, as: NativeSecretKeySpec.self) { return key.data }
        if case .array(let array)? = object(at: handle) {
            return Data(array.words.map { UInt8(truncatingIfNeeded: $0) })
        }
        return nil
    }

    private func installCipherCoverageStandIns() {
        let cipher = "javax.crypto.Cipher"
        register("\(cipher).getInstance(Ljava/lang/String;)Ljavax/crypto/Cipher;") { vm, args in
            .object(vm.allocateForeign(cipher, NativeCipher(transformation: vm.text(args, 0))))
        }
        register("\(cipher).getInstance(Ljava/lang/String;Ljava/lang/String;)Ljavax/crypto/Cipher;") { vm, args in
            .object(vm.allocateForeign(cipher, NativeCipher(transformation: vm.text(args, 0))))
        }
        register("\(cipher).getInstance(Ljava/lang/String;Ljava/security/Provider;)Ljavax/crypto/Cipher;") { vm, args in
            .object(vm.allocateForeign(cipher, NativeCipher(transformation: vm.text(args, 0))))
        }
        let initDescriptors = [
            "(ILjava/security/Key;)V",
            "(ILjava/security/Key;Ljava/security/spec/AlgorithmParameterSpec;)V",
            "(ILjava/security/Key;Ljava/security/SecureRandom;)V",
            "(ILjava/security/Key;Ljava/security/spec/AlgorithmParameterSpec;Ljava/security/SecureRandom;)V",
        ]
        for descriptor in initDescriptors {
        register("\(cipher).init\(descriptor)") { vm, args in
                guard let cipher = vm.payload(at: vm.handle(args, 0), as: NativeCipher.self) else { return .void }
                cipher.mode = vm.int(args, 1)
                cipher.key = vm.coverageCipherKey(vm.handle(args, 2)) ?? Data()
                cipher.iv = Data()
                cipher.buffer = Data()
                if descriptor.contains("AlgorithmParameterSpec") {
                    let parameterHandle = vm.handle(args, 3)
                    if let iv = vm.payload(at: parameterHandle, as: NativeIvSpec.self) {
                        cipher.iv = iv.iv
                    } else if let gcm = vm.payload(at: parameterHandle, as: NativeGCMSpec.self) {
                        cipher.iv = gcm.iv
                        cipher.tagLength = Int(gcm.tagLength)
                    }
                }
                return .void
            }
        }
        register("\(cipher).update([B)[B") { vm, args in
            if let cipher = vm.payload(at: vm.handle(args, 0), as: NativeCipher.self) {
                cipher.buffer.append(vm.byteArrayData(vm.handle(args, 1)))
            }
            return .object(vm.byteArray(Data()))
        }
        register("\(cipher).update([BII)[B") { vm, args in
            guard let cipher = vm.payload(at: vm.handle(args, 0), as: NativeCipher.self),
                  case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .object(vm.byteArray(Data())) }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            cipher.buffer.append(contentsOf: array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.byteArray(Data()))
        }
        register("\(cipher).doFinal()[B") { vm, args in
            guard let cipher = vm.payload(at: vm.handle(args, 0), as: NativeCipher.self) else { return .object(0) }
            let result = vm.coverageCipherRun(cipher, cipher.buffer)
            cipher.buffer = Data()
            return .object(vm.byteArray(result))
        }
        register("\(cipher).doFinal([B)[B") { vm, args in
            guard let cipher = vm.payload(at: vm.handle(args, 0), as: NativeCipher.self) else { return .object(0) }
            let result = vm.coverageCipherRun(cipher, cipher.buffer + vm.byteArrayData(vm.handle(args, 1)))
            cipher.buffer = Data()
            return .object(vm.byteArray(result))
        }
        register("\(cipher).doFinal([BII)[B") { vm, args in
            guard let cipher = vm.payload(at: vm.handle(args, 0), as: NativeCipher.self),
                  case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .object(0) }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            let input = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            let result = vm.coverageCipherRun(cipher, cipher.buffer + input)
            cipher.buffer = Data()
            return .object(vm.byteArray(result))
        }
        register("\(cipher).getIV()[B") { vm, args in
            .object(vm.byteArray(vm.payload(at: vm.handle(args, 0), as: NativeCipher.self)?.iv ?? Data()))
        }
        register("\(cipher).getBlockSize()I") { _, _ in .int(16) }
        register("\(cipher).getOutputSize(I)I") { vm, args in
            .int(vm.int(args, 1) &+ 16)
        }
        register("\(cipher).getAlgorithm()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeCipher.self)?.transformation ?? ""))
        }
        register("\(cipher).getProvider()Ljava/security/Provider;") { vm, _ in
            .object(vm.allocateForeign("java.security.Provider", "BC"))
        }

        let ivSpec = "javax.crypto.spec.IvParameterSpec"
        register("\(ivSpec).<init>([B)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("IvParameterSpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeIvSpec(vm.byteArrayData(vm.handle(args, 1)))
            return .void
        }
        register("\(ivSpec).<init>([BII)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("IvParameterSpec.<init>") }
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .void }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            vm.foreign[vm.handle(args, 0)] = NativeIvSpec(Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) }))
            return .void
        }
        register("\(ivSpec).getIV()[B") { vm, args in
            .object(vm.byteArray(vm.payload(at: vm.handle(args, 0), as: NativeIvSpec.self)?.iv ?? Data()))
        }
        let gcmSpec = "javax.crypto.spec.GCMParameterSpec"
        register("\(gcmSpec).<init>(I[B)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("GCMParameterSpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeGCMSpec(vm.int(args, 1), vm.byteArrayData(vm.handle(args, 2)))
            return .void
        }
        register("\(gcmSpec).<init>(I[BII)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("GCMParameterSpec.<init>") }
            guard case .array(let array)? = vm.object(at: vm.handle(args, 2)) else { return .void }
            let offset = min(max(Int(vm.int(args, 3)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 4)), 0), array.words.count - offset)
            let iv = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            vm.foreign[vm.handle(args, 0)] = NativeGCMSpec(vm.int(args, 1), iv)
            return .void
        }
        register("\(gcmSpec).getIV()[B") { vm, args in
            .object(vm.byteArray(vm.payload(at: vm.handle(args, 0), as: NativeGCMSpec.self)?.iv ?? Data()))
        }
        register("\(gcmSpec).getTLen()I") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeGCMSpec.self)?.tagLength ?? 128)
        }

        register("javax.crypto.Mac.getInstance(Ljava/lang/String;)Ljavax/crypto/Mac;") { vm, args in
            .object(vm.allocateForeign("javax.crypto.Mac", NativeMac(vm.text(args, 0))))
        }
        register("javax.crypto.Mac.getInstance(Ljava/lang/String;Ljava/lang/String;)Ljavax/crypto/Mac;") { vm, args in
            .object(vm.allocateForeign("javax.crypto.Mac", NativeMac(vm.text(args, 0))))
        }
        register("javax.crypto.spec.OAEPParameterSpec.getDigestAlgorithm()Ljava/lang/String;") { vm, _ in
            .object(vm.stringHandle("SHA-256"))
        }
    }

    func coverageCipherRun(_ cipher: NativeCipher, _ input: Data) -> Data {
        let parts = cipher.parts
        let algorithm = parts.first ?? "AES"
        let mode = parts.count > 1 ? parts[1] : "ECB"
        let encrypt = cipher.mode != 2
        if algorithm.hasPrefix("AES") {
            if mode == "GCM" {
                return coverageGCM(cipher, input, encrypt: encrypt)
            }
            return coverageAESCBC(cipher, input, encrypt: encrypt, ecb: mode == "ECB")
        }
        if algorithm.hasPrefix("DESEDE") || algorithm.hasPrefix("DES") {
            return coverageAESCBC(cipher, input, encrypt: encrypt, ecb: mode == "ECB", des: true)
        }
        // Unknown transformation: return the input unchanged rather than losing it.
        return input
    }

    private func coverageGCM(_ cipher: NativeCipher, _ input: Data, encrypt: Bool) -> Data {
        guard let nonce = try? AES.GCM.Nonce(data: cipher.iv), cipher.key.count == 16 || cipher.key.count == 24 || cipher.key.count == 32 else {
            return input
        }
        let key = SymmetricKey(data: cipher.key)
        if encrypt {
            guard let sealed = try? AES.GCM.seal(input, using: key, nonce: nonce) else { return input }
            return sealed.ciphertext + sealed.tag
        }
        guard input.count >= 16 else { return Data() }
        let ciphertext = input.prefix(input.count - 16)
        let tag = input.suffix(16)
        guard let box = try? AES.GCM.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: tag),
              let opened = try? AES.GCM.open(box, using: key) else { return Data() }
        return opened
    }

    private func coverageAESCBC(_ cipher: NativeCipher, _ input: Data, encrypt: Bool, ecb: Bool, des: Bool = false) -> Data {
        let algorithm = des ? CCAlgorithm(kCCAlgorithmDES) : CCAlgorithm(kCCAlgorithmAES)
        let blockSize = des ? kCCBlockSizeDES : kCCBlockSizeAES128
        var output = Data(count: input.count + blockSize)
        var outputLength = 0
        var options = CCOptions(kCCOptionPKCS7Padding)
        if ecb { options |= CCOptions(kCCOptionECBMode) }
        let capacity = output.count
        let inputCount = input.count
        let key = cipher.key
        let iv = cipher.iv
        let keyCount = key.count
        let status = output.withUnsafeMutableBytes { outPtr in
            input.withUnsafeBytes { inPtr in
                key.withUnsafeBytes { keyPtr in
                    iv.withUnsafeBytes { ivPtr in
                        CCCrypt(
                            CCOperation(encrypt ? kCCEncrypt : kCCDecrypt),
                            algorithm,
                            options,
                            keyPtr.baseAddress,
                            keyCount,
                            iv.isEmpty ? nil : ivPtr.baseAddress,
                            inPtr.baseAddress,
                            inputCount,
                            outPtr.baseAddress,
                            capacity,
                            &outputLength
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { return Data() }
        return output.prefix(outputLength)
    }

    // MARK: - android.util.Base64

    private func installBase64CoverageStandIns() {
        let base64 = "android.util.Base64"
        register("\(base64).encode([BI)[B") { vm, args in
            let data = vm.byteArrayData(vm.handle(args, 0))
            let flags = Int(vm.int(args, 1))
            return .object(vm.byteArray(vm.coverageAndroidBase64Encode(data, flags: flags)))
        }
        register("\(base64).encode([BIII)[B") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(vm.byteArray(Data())) }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.byteArray(vm.coverageAndroidBase64Encode(data, flags: Int(vm.int(args, 3)))))
        }
        register("\(base64).encodeToString([BI)Ljava/lang/String;") { vm, args in
            let data = vm.byteArrayData(vm.handle(args, 0))
            let text = String(decoding: vm.coverageAndroidBase64Encode(data, flags: Int(vm.int(args, 1))), as: UTF8.self)
            return .object(vm.stringHandle(text))
        }
        register("\(base64).encodeToString([BIII)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(vm.stringHandle("")) }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            let text = String(decoding: vm.coverageAndroidBase64Encode(data, flags: Int(vm.int(args, 3))), as: UTF8.self)
            return .object(vm.stringHandle(text))
        }
        register("\(base64).decode([BIII)[B") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(vm.byteArray(Data())) }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.byteArray(vm.coverageAndroidBase64Decode(data, flags: Int(vm.int(args, 3)))))
        }
        register("android.util.Base64InputStream.<init>(Ljava/io/InputStream;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Base64InputStream.<init>") }
            let input = vm.stream(args, 1, "Base64InputStream.<init>").remaining
            let flags = Int(vm.int(args, 2))
            vm.foreign[vm.handle(args, 0)] = NativeSource(vm.coverageAndroidBase64Decode(input, flags: flags))
            return .void
        }
        register("android.util.Base64OutputStream.<init>(Ljava/io/OutputStream;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Base64OutputStream.<init>") }
            let sink = NativeCoverageOutput(target: vm.handle(args, 1))
            sink.base64Flags = Int(vm.int(args, 2))
            vm.foreign[vm.handle(args, 0)] = sink
            return .void
        }
        register("android.util.Base64OutputStream.<init>(Ljava/io/OutputStream;II)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Base64OutputStream.<init>") }
            let sink = NativeCoverageOutput(target: vm.handle(args, 1))
            sink.base64Flags = Int(vm.int(args, 2))
            vm.foreign[vm.handle(args, 0)] = sink
            return .void
        }
        for owner in ["android.util.Base64OutputStream"] {
            register("\(owner).write([BII)V") { vm, args in
                guard let sink = vm.payload(at: vm.handle(args, 0), as: NativeCoverageOutput.self),
                      case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .void }
                let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
                let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
                sink.buffer.append(contentsOf: array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
                return .void
            }
            register("\(owner).write(I)V") { vm, args in
                vm.payload(at: vm.handle(args, 0), as: NativeCoverageOutput.self)?.buffer.append(UInt8(truncatingIfNeeded: vm.int(args, 1)))
                return .void
            }
            register("\(owner).close()V") { vm, args in
                vm.coverageFinishOutput(vm.handle(args, 0))
                return .void
            }
            register("\(owner).flush()V") { _, _ in .void }
        }
    }

    private func coverageAndroidBase64Decode(_ data: Data, flags: Int) -> Data {
        var text = String(decoding: data, as: UTF8.self).filter { !$0.isWhitespace }
        if flags & 8 != 0 {
            text = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        }
        let padding = (4 - text.count % 4) % 4
        if padding > 0 { text += String(repeating: "=", count: padding) }
        return Data(base64Encoded: text, options: .ignoreUnknownCharacters) ?? Data()
    }

    // MARK: - Security helpers

    private func installSecurityCoverageStandIns() {
        let digest = "java.security.MessageDigest"
        register("\(digest).<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("MessageDigest.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeDigest(vm.text(args, 1))
            return .void
        }
        register("\(digest).engineUpdate(Ljava/nio/ByteBuffer;)V") { vm, args in
            if let digest = vm.payload(at: vm.handle(args, 0), as: NativeDigest.self),
               let buffer = vm.payload(at: vm.handle(args, 1), as: NativeByteBuffer.self) {
                digest.data.append(buffer.data)
            }
            return .void
        }
        register("java.security.SecureRandom.getInstanceStrong()Ljava/security/SecureRandom;") { vm, _ in
            .object(vm.allocateForeign("java.security.SecureRandom", NativeRandom(seed: Int64(Date().timeIntervalSince1970 * 1000))))
        }
        register("java.security.spec.ECGenParameterSpec.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ECGenParameterSpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.text(args, 1)
            return .void
        }
        register("java.security.spec.ECPoint.<init>(Ljava/math/BigInteger;Ljava/math/BigInteger;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ECPoint.<init>") }
            let x = vm.payload(at: vm.handle(args, 1), as: NativeBigInteger.self)
            let y = vm.payload(at: vm.handle(args, 2), as: NativeBigInteger.self)
            vm.foreign[vm.handle(args, 0)] = NativeECPoint(x: x, y: y)
            return .void
        }
        register("java.security.spec.ECPublicKeySpec.<init>(Ljava/security/spec/ECPoint;Ljava/security/spec/ECParameterSpec;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ECPublicKeySpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.security.spec.X509EncodedKeySpec.<init>([B)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("X509EncodedKeySpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.byteArrayData(vm.handle(args, 1))
            return .void
        }
        register("java.security.spec.X509EncodedKeySpec.getEncoded()[B") { vm, args in
            .object(vm.byteArray(vm.payload(at: vm.handle(args, 0), as: Data.self) ?? Data()))
        }
        let generator = "java.security.KeyPairGenerator"
        register("\(generator).getInstance(Ljava/lang/String;)Ljava/security/KeyPairGenerator;") { vm, args in
            .object(vm.allocateForeign(generator, vm.text(args, 0)))
        }
        register("\(generator).getInstance(Ljava/lang/String;Ljava/lang/String;)Ljava/security/KeyPairGenerator;") { vm, args in
            .object(vm.allocateForeign(generator, vm.text(args, 0)))
        }
        register("\(generator).initialize(I)V") { _, _ in .void }
        register("\(generator).initialize(ILjava/security/SecureRandom;)V") { _, _ in .void }
        register("\(generator).initialize(Ljava/security/spec/AlgorithmParameterSpec;)V") { _, _ in .void }
        register("\(generator).initialize(Ljava/security/spec/AlgorithmParameterSpec;Ljava/security/SecureRandom;)V") { _, _ in .void }
        register("\(generator).generateKeyPair()Ljava/security/KeyPair;") { vm, _ in
            let privateKey = vm.allocateForeign("java.security.PrivateKey", NSNull())
            let publicKey = vm.allocateForeign("java.security.PublicKey", NSNull())
            return .object(vm.allocateForeign("java.security.KeyPair", NativeKeyPair(privateKey: privateKey, publicKey: publicKey)))
        }
        register("java.security.KeyPair.getPublic()Ljava/security/PublicKey;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeKeyPair.self)?.publicKey ?? 0)
        }
        register("java.security.KeyPair.getPrivate()Ljava/security/PrivateKey;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeKeyPair.self)?.privateKey ?? 0)
        }
        let signature = "java.security.Signature"
        register("\(signature).getInstance(Ljava/lang/String;)Ljava/security/Signature;") { vm, args in
            .object(vm.allocateForeign(signature, NativeCoverageSigner(vm.text(args, 0))))
        }
        register("\(signature).getInstance(Ljava/lang/String;Ljava/lang/String;)Ljava/security/Signature;") { vm, args in
            .object(vm.allocateForeign(signature, NativeCoverageSigner(vm.text(args, 0))))
        }
        register("\(signature).initSign(Ljava/security/PrivateKey;)V") { vm, args in
            if let signer = vm.payload(at: vm.handle(args, 0), as: NativeCoverageSigner.self) {
                signer.privateKey = P256.Signing.PrivateKey()
                signer.data = Data()
            }
            return .void
        }
        register("\(signature).initVerify(Ljava/security/PublicKey;)V") { vm, args in
            if let signer = vm.payload(at: vm.handle(args, 0), as: NativeCoverageSigner.self) {
                signer.publicKey = P256.Signing.PrivateKey().publicKey
                signer.data = Data()
            }
            return .void
        }
        register("\(signature).update([B)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageSigner.self)?.data.append(vm.byteArrayData(vm.handle(args, 1)))
            return .void
        }
        register("\(signature).update([BII)V") { vm, args in
            guard let signer = vm.payload(at: vm.handle(args, 0), as: NativeCoverageSigner.self),
                  case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .void }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            signer.data.append(contentsOf: array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .void
        }
        register("\(signature).sign()[B") { vm, args in
            guard let signer = vm.payload(at: vm.handle(args, 0), as: NativeCoverageSigner.self),
                  let key = signer.privateKey,
                  let signature = try? key.signature(for: signer.data) else { return .object(vm.byteArray(Data())) }
            return .object(vm.byteArray(signature.derRepresentation))
        }
        register("\(signature).verify([B)Z") { vm, args in
            guard let signer = vm.payload(at: vm.handle(args, 0), as: NativeCoverageSigner.self),
                  let key = signer.publicKey,
                  let signature = try? P256.Signing.ECDSASignature(derRepresentation: vm.byteArrayData(vm.handle(args, 1))) else { return .int(0) }
            return .int(key.isValidSignature(signature, for: signer.data) ? 1 : 0)
        }
        register("javax.crypto.KeyAgreement.getInstance(Ljava/lang/String;)Ljavax/crypto/KeyAgreement;") { vm, args in
            .object(vm.allocateForeign("javax.crypto.KeyAgreement", vm.text(args, 0)))
        }
        register("javax.crypto.SecretKeyFactory.getInstance(Ljava/lang/String;)Ljavax/crypto/SecretKeyFactory;") { vm, args in
            .object(vm.allocateForeign("javax.crypto.SecretKeyFactory", vm.text(args, 0)))
        }
        register("javax.crypto.spec.PBEKeySpec.<init>([CBII)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PBEKeySpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.security.AccessController.doPrivileged(Ljava/security/PrivilegedAction;)Ljava/lang/Object;") { vm, args in
            let action = vm.handle(args, 0)
            if let outcome = try? vm.call(method: "run", descriptor: "()Ljava/lang/Object;", on: action) {
                return outcome.value
            }
            return .object(0)
        }
        register("java.security.AccessController.doPrivileged(Ljava/security/PrivilegedExceptionAction;)Ljava/lang/Object;") { vm, args in
            let action = vm.handle(args, 0)
            if let outcome = try? vm.call(method: "run", descriptor: "()Ljava/lang/Object;", on: action) {
                return outcome.value
            }
            return .object(0)
        }
        register("java.security.AccessController.doPrivileged(Ljava/security/PrivilegedAction;Ljava/security/AccessControlContext;)Ljava/lang/Object;") { vm, args in
            let action = vm.handle(args, 0)
            if let outcome = try? vm.call(method: "run", descriptor: "()Ljava/lang/Object;", on: action) {
                return outcome.value
            }
            return .object(0)
        }
    }

    // MARK: - java.text.Normalizer

    private func installNormalizerCoverageStandIns() {
        register("java.text.Normalizer.normalize(Ljava/lang/CharSequence;Ljava/text/Normalizer$Form;)Ljava/lang/String;") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 0))
            let form = vm.payload(at: vm.handle(args, 1), as: NativeEnum.self)?.name ?? "NFC"
            let normalized: String
            switch form {
            case "NFD": normalized = text.decomposedStringWithCanonicalMapping
            case "NFKC": normalized = text.precomposedStringWithCompatibilityMapping
            case "NFKD": normalized = text.decomposedStringWithCompatibilityMapping
            default: normalized = text.precomposedStringWithCanonicalMapping
            }
            return .object(vm.stringHandle(normalized))
        }
        register("java.text.Normalizer.isNormalized(Ljava/lang/CharSequence;Ljava/text/Normalizer$Form;)Z") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 0))
            let form = vm.payload(at: vm.handle(args, 1), as: NativeEnum.self)?.name ?? "NFC"
            let normalized: String
            switch form {
            case "NFD": normalized = text.decomposedStringWithCanonicalMapping
            case "NFKC": normalized = text.precomposedStringWithCompatibilityMapping
            case "NFKD": normalized = text.decomposedStringWithCompatibilityMapping
            default: normalized = text.precomposedStringWithCanonicalMapping
            }
            return .int(normalized == text ? 1 : 0)
        }
    }
}
