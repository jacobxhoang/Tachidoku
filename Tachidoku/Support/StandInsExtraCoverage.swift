//
//  StandInsExtraCoverage.swift
//  Tachidoku
//
//  The last set of stand-ins a full sweep over the published extensions calls:
//  QuickJS, image decoders, desktop Swing classes some extensions carry,
//  remaining Java utility and Android helpers, and a few coroutine elements.
//

import Foundation
import JavaScriptCore
import CoreGraphics
import ImageIO

final class NativeCoverageQuickJs {
    let context: JSContext?
    var closed = false

    init() {
        context = JSContext()
    }
}

final class NativeCoverageImageDecoder {
    let bitmap: UInt32

    init(bitmap: UInt32) {
        self.bitmap = bitmap
    }
}

final class NativeCoverageCharBuffer {
    var text: String
    var position = 0

    init(_ text: String) {
        self.text = text
    }
}

final class NativeCoverageComparatorChain {
    let first: UInt32
    let second: UInt32

    init(_ first: UInt32, _ second: UInt32) {
        self.first = first
        self.second = second
    }
}

final class NativeCoverageProxy {
    let handler: UInt32
    let interfaces: [String]

    init(handler: UInt32, interfaces: [String]) {
        self.handler = handler
        self.interfaces = interfaces
    }
}

final class NativeStringJoiner {
    let delimiter: String
    let prefix: String
    let suffix: String
    var text: String

    init(_ delimiter: String, _ prefix: String, _ suffix: String) {
        self.delimiter = delimiter
        self.prefix = prefix
        self.suffix = suffix
        text = prefix
    }
}

final class NativeCoverageThreadLocal {
    let supplier: UInt32
    var value: UInt32 = 0

    init(_ supplier: UInt32) {
        self.supplier = supplier
    }
}

final class NativeCoverageIterator {
    let items: [UInt32]
    var position = 0

    init(_ items: [UInt32]) {
        self.items = items
    }
}

final class NativeCoverageListIterator {
    let list: NativeList?
    let array: HeapArray?
    var position: Int

    init(list: NativeList?, array: HeapArray?, position: Int) {
        self.list = list
        self.array = array
        self.position = position
    }

    var items: [UInt32] {
        list?.items ?? array?.words ?? []
    }

    func replaceItems(_ values: [UInt32]) {
        if let list {
            list.items = values
        } else if let array {
            let count = min(array.words.count, values.count)
            for index in 0..<count { array.words[index] = values[index] }
        }
    }
}

extension VirtualMachine {
    func installExtraCoverageStandIns() {
        installQuickJSCoverageStandIns()
        installCollectionConstructorCoverageStandIns()
        installExtraExceptionCoverageStandIns()
        installSecurityAndReflectionExtrasStandIns()
        installJavaUtilityExtrasStandIns()
        installAndroidExtrasStandIns()
        installImageDecoderCoverageStandIns()
        installDesktopCoverageStandIns()
        installLastMinuteCoverageStandIns()
        installFinalCoverageStandIns()
    }

    // MARK: - QuickJS

    private func installQuickJSCoverageStandIns() {
        let quick = "app.cash.quickjs.QuickJs"
        register("\(quick).create()Lapp/cash/quickjs/QuickJs;") { vm, _ in
            .object(vm.allocateForeign(quick, NativeCoverageQuickJs()))
        }
        func evaluate(_ vm: VirtualMachine, _ args: [UInt32], _ index: Int) -> RuntimeValue {
            guard let quick = vm.payload(at: vm.handle(args, 0), as: NativeCoverageQuickJs.self),
                  let context = quick.context else { return .object(0) }
            let script = vm.text(args, index)
            let value = context.evaluateScript(script)
            return vm.coverageJSValue(value)
        }
        register("\(quick).evaluate(Ljava/lang/String;)Ljava/lang/Object;") { vm, args in
            evaluate(vm, args, 1)
        }
        register("\(quick).execute(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            evaluate(vm, args, 1)
        }
        register("\(quick).executeInteger(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/Integer;") { vm, args in
            let result = evaluate(vm, args, 1)
            return .object(vm.boxedInt(vm.intOf(vm.runtimeHandle(result))))
        }
        register("\(quick).executeString(Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/String;") { vm, args in
            let result = evaluate(vm, args, 1)
            return .object(vm.stringHandle(vm.stringValue(of: vm.runtimeHandle(result))))
        }
        register("\(quick).executeBoolean(Ljava/lang/String;[Ljava/lang/Object;)Z") { vm, args in
            let result = evaluate(vm, args, 1)
            return .int(vm.boolOf(vm.runtimeHandle(result)) ? 1 : 0)
        }
        register("\(quick).executeDouble(Ljava/lang/String;[Ljava/lang/Object;)D") { vm, args in
            let result = evaluate(vm, args, 1)
            return .double(vm.doubleOf(vm.runtimeHandle(result)))
        }
        for (name, descriptor) in [
            ("setMaxStackSize", "(I)V"),
            ("setMemoryLimit", "(J)V"),
            ("setInterruptHandler", "(Lapp/cash/quickjs/QuickJs$InterruptHandler;)V"),
        ] {
            register("\(quick).\(name)\(descriptor)") { _, _ in .void }
        }
        register("\(quick).close()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageQuickJs.self)?.closed = true
            return .void
        }
        let _ = evaluate
    }

    private func coverageJSValue(_ value: JSValue?) -> RuntimeValue {
        guard let value, !value.isUndefined, !value.isNull else { return .object(0) }
        if value.isString {
            return .object(stringHandle(value.toString() ?? ""))
        }
        if value.isBoolean {
            return .object(boxedBoolean(value.toBool()))
        }
        if value.isNumber {
            if let number = value.toNumber()?.doubleValue {
                if number == number.rounded(), number >= Double(Int32.min), number <= Double(Int32.max) {
                    return .object(boxedInt(Int32(number)))
                }
                return .object(boxedDouble(number))
            }
        }
        if let object = value.toObject(), JSONSerialization.isValidJSONObject(object),
           let data = try? JSONSerialization.data(withJSONObject: object) {
            return .object(stringHandle(String(decoding: data, as: UTF8.self)))
        }
        return .object(0)
    }

    // MARK: - Collection constructors

    private func installCollectionConstructorCoverageStandIns() {
        for owner in ["java.util.ArrayList", "java.util.HashSet", "java.util.LinkedHashSet", "java.util.LinkedList", "java.util.ArrayDeque"] {
            register("\(owner).<init>(Ljava/util/Collection;)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                let items = vm.elements(of: vm.handle(args, 1)) ?? []
                let className: String
                if owner.contains("HashSet") { className = owner } else { className = owner }
                vm.foreign[vm.handle(args, 0)] = NativeList(items)
                _ = className
                return .void
            }
        }
        for (owner, className) in [("java.util.EnumMap", "java.util.EnumMap"), ("java.util.IdentityHashMap", "java.util.IdentityHashMap")] {
            register("\(owner).<init>(Ljava/lang/Class;)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeMap()
                _ = className
                return .void
            }
            register("\(owner).<init>(I)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeMap()
                return .void
            }
        }
        register("java.util.concurrent.LinkedBlockingDeque.<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("LinkedBlockingDeque.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeList()
            return .void
        }
        register("java.util.concurrent.ConcurrentHashMap.<init>(IFI)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ConcurrentHashMap.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeMap()
            return .void
        }
        register("java.util.concurrent.ForkJoinPool.commonPool()Ljava/util/concurrent/ForkJoinPool;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ForkJoinPool", NSNull()))
        }
        register("java.util.concurrent.Executors.newCachedThreadPool()Ljava/util/concurrent/ExecutorService;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
        }
        register("java.util.concurrent.Executors.newCachedThreadPool(Ljava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ExecutorService;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
        }
        register("java.util.concurrent.Executors.newFixedThreadPool(I)Ljava/util/concurrent/ExecutorService;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
        }
        register("java.util.concurrent.Executors.newSingleThreadExecutor()Ljava/util/concurrent/ExecutorService;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
        }
        register("java.util.concurrent.Executors.newSingleThreadExecutor(Ljava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ExecutorService;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
        }
        register("java.util.concurrent.Executors.newSingleThreadScheduledExecutor(Ljava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ScheduledExecutorService;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
        }
        register("java.util.Timer.<init>(Z)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Timer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.util.Timer.<init>(Ljava/lang/String;Z)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Timer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.util.Timer.cancel()V") { _, _ in .void }
        register("java.util.Timer.purge()I") { _, _ in .int(0) }
    }

    // MARK: - Exceptions the extensions raise

    private func installExtraExceptionCoverageStandIns() {
        for owner in [
            "java.lang.reflect.UndeclaredThrowableException", "java.lang.NoSuchMethodError",
            "java.lang.ExceptionInInitializerError", "java.net.MalformedURLException",
            "java.net.ProtocolException", "java.security.NoSuchAlgorithmException",
            "java.security.InvalidKeyException", "java.security.InvalidAlgorithmParameterException",
            "java.security.NoSuchProviderException", "java.security.SignatureException",
            "java.security.KeyManagementException", "javax.crypto.BadPaddingException",
            "javax.crypto.IllegalBlockSizeException", "javax.crypto.NoSuchPaddingException",
            "java.io.CharConversionException", "java.io.UnsupportedEncodingException",
            "java.nio.channels.ClosedChannelException", "java.util.ConcurrentModificationException",
        ] {
            register("\(owner).<init>()V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeThrowable(nil)
                return .void
            }
            for descriptor in ["(Ljava/lang/String;)V", "(Ljava/lang/Throwable;)V", "(Ljava/lang/String;Ljava/lang/Throwable;)V"] {
                register("\(owner).<init>\(descriptor)") { vm, args in
                    guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                    let message: String?
                    if descriptor == "(Ljava/lang/Throwable;)V" {
                        message = nil
                    } else if vm.handle(args, 1) != 0 {
                        message = vm.stringValue(of: vm.handle(args, 1))
                    } else {
                        message = nil
                    }
                    vm.foreign[vm.handle(args, 0)] = NativeThrowable(message)
                    return .void
                }
            }
        }
    }

    // MARK: - Security, reflection and class loading extras

    private func installSecurityAndReflectionExtrasStandIns() {
        register("java.security.KeyFactory.getInstance(Ljava/lang/String;)Ljava/security/KeyFactory;") { vm, args in
            .object(vm.allocateForeign("java.security.KeyFactory", vm.text(args, 0)))
        }
        register("java.security.KeyFactory.getInstance(Ljava/lang/String;Ljava/lang/String;)Ljava/security/KeyFactory;") { vm, args in
            .object(vm.allocateForeign("java.security.KeyFactory", vm.text(args, 0)))
        }
        register("java.security.AlgorithmParameters.getInstance(Ljava/lang/String;)Ljava/security/AlgorithmParameters;") { vm, args in
            .object(vm.allocateForeign("java.security.AlgorithmParameters", vm.text(args, 0)))
        }
        register("java.security.AlgorithmParameters.getInstance(Ljava/lang/String;Ljava/lang/String;)Ljava/security/AlgorithmParameters;") { vm, args in
            .object(vm.allocateForeign("java.security.AlgorithmParameters", vm.text(args, 0)))
        }
        register("java.security.cert.CertificateFactory.getInstance(Ljava/lang/String;)Ljava/security/cert/CertificateFactory;") { vm, args in
            .object(vm.allocateForeign("java.security.cert.CertificateFactory", vm.text(args, 0)))
        }
        register("java.security.cert.CertificateFactory.generateCertificate(Ljava/io/InputStream;)Ljava/security/cert/Certificate;") { vm, args in
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.remaining ?? Data()
            return .object(vm.allocateForeign("java.security.cert.Certificate", data))
        }
        register("javax.net.ssl.SSLContext.getInstance(Ljava/lang/String;)Ljavax/net/ssl/SSLContext;") { vm, _ in
            .object(vm.allocateForeign("javax.net.ssl.SSLContext", NSNull()))
        }
        register("javax.net.ssl.SSLContext.getInstance(Ljava/lang/String;Ljava/lang/String;)Ljavax/net/ssl/SSLContext;") { vm, _ in
            .object(vm.allocateForeign("javax.net.ssl.SSLContext", NSNull()))
        }
        register("javax.crypto.spec.PBEKeySpec.<init>([C[BII)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PBEKeySpec.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.lang.reflect.AccessibleObject.setAccessible([Ljava/lang/reflect/AccessibleObject;Z)V") { _, _ in .void }
        register("java.lang.reflect.AccessibleObject.setAccessible(Ljava/lang/Object;Z)V") { _, _ in .void }
        register("java.lang.reflect.Array.newInstance(Ljava/lang/Class;[I)Ljava/lang/Object;") { vm, args in
            var count = 1
            if case .array(let dimensions)? = vm.object(at: vm.handle(args, 1)), let first = dimensions.words.first {
                count = Int(first)
            }
            let words = [UInt32](repeating: 0, count: max(count, 0))
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Object;", words: words))))
        }
        register("java.security.AccessControlContext.<init>([Ljava/security/ProtectionDomain;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AccessControlContext.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.security.AccessController.getContext()Ljava/security/AccessControlContext;") { vm, _ in
            .object(vm.allocateForeign("java.security.AccessControlContext", NSNull()))
        }
        register("java.security.CodeSource.<init>(Ljava/net/URL;[Ljava/security/cert/Certificate;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("CodeSource.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.security.Policy.getPolicy()Ljava/security/Policy;") { vm, _ in
            .object(vm.allocateForeign("java.security.Policy", NSNull()))
        }
        register("java.security.ProtectionDomain.<init>(Ljava/security/CodeSource;Ljava/security/PermissionCollection;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ProtectionDomain.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.security.SecureClassLoader.<init>(Ljava/lang/ClassLoader;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SecureClassLoader.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("dalvik.system.DexClassLoader.<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/ClassLoader;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("DexClassLoader.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.util.ResourceBundle.getBundle(Ljava/lang/String;Ljava/util/Locale;)Ljava/util/ResourceBundle;") { vm, args in
            .object(vm.allocateForeign("java.util.PropertyResourceBundle", NativeBundle(entries: [:])))
        }
        register("java.util.ResourceBundle.getBundle(Ljava/lang/String;)Ljava/util/ResourceBundle;") { vm, args in
            .object(vm.allocateForeign("java.util.PropertyResourceBundle", NativeBundle(entries: [:])))
        }
        register("java.util.jar.Manifest.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Manifest.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("javax.lang.model.SourceVersion.latestSupported()Ljavax/lang/model/SourceVersion;") { vm, _ in
            .object(vm.enumConstant(owner: "javax.lang.model.SourceVersion", names: ["RELEASE_17"], wanted: "RELEASE_17"))
        }
        register("java.lang.System.setProperties(Ljava/util/Properties;)V") { _, _ in .void }
        register("java.lang.Boolean.getBoolean(Ljava/lang/String;)Z") { _, _ in .int(0) }
        register("java.lang.ThreadGroup.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ThreadGroup.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.lang.ref.SoftReference.<init>(Ljava/lang/Object;Ljava/lang/ref/ReferenceQueue;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SoftReference.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBox(vm.handle(args, 1))
            return .void
        }
        register("java.lang.ref.ReferenceQueue.<init>()V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ReferenceQueue.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
    }

    // MARK: - Java utility extras

    private func installJavaUtilityExtrasStandIns() {
        let file = "java.io.File"
        register("\(file).createTempFile(Ljava/lang/String;Ljava/lang/String;)Ljava/io/File;") { vm, args in
            let prefix = vm.text(args, 0)
            let suffix = vm.text(args, 1)
            let name = "\(prefix)\(UUID().uuidString.lowercased())\(suffix)"
            let path = (NSTemporaryDirectory() as NSString).appendingPathComponent(name)
            FileManager.default.createFile(atPath: path, contents: Data())
            return .object(vm.allocateForeign(file, NativeFile(path)))
        }
        register("\(file).createTempFile(Ljava/lang/String;Ljava/lang/String;Ljava/io/File;)Ljava/io/File;") { vm, args in
            let prefix = vm.text(args, 0)
            let suffix = vm.text(args, 1)
            let directory = vm.payload(at: vm.handle(args, 2), as: NativeFile.self)?.path ?? NSTemporaryDirectory()
            try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            let name = "\(prefix)\(UUID().uuidString.lowercased())\(suffix)"
            let path = (directory as NSString).appendingPathComponent(name)
            FileManager.default.createFile(atPath: path, contents: Data())
            return .object(vm.allocateForeign(file, NativeFile(path)))
        }
        register("java.io.FileReader.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileReader.<init>") }
            let data = FileManager.default.contents(atPath: vm.text(args, 1)) ?? Data()
            vm.foreign[vm.handle(args, 0)] = NativeReader(String(decoding: data, as: UTF8.self))
            return .void
        }
        register("java.io.FileReader.<init>(Ljava/io/File;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FileReader.<init>") }
            let path = vm.payload(at: vm.handle(args, 1), as: NativeFile.self)?.path ?? ""
            let data = FileManager.default.contents(atPath: path) ?? Data()
            vm.foreign[vm.handle(args, 0)] = NativeReader(String(decoding: data, as: UTF8.self))
            return .void
        }
        register("java.io.FilterReader.<init>(Ljava/io/Reader;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FilterReader.<init>") }
            let text = vm.payload(at: vm.handle(args, 1), as: NativeReader.self)?.text ?? ""
            vm.foreign[vm.handle(args, 0)] = NativeReader(text)
            return .void
        }
        register("kotlin.io.TextStreamsKt.readText(Ljava/io/Reader;)Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeReader.self)?.text ?? ""))
        }

        let byteBuffer = "java.nio.ByteBuffer"
        register("\(byteBuffer).allocate(I)Ljava/nio/ByteBuffer;") { vm, args in
            let count = max(Int(vm.int(args, 0)), 0)
            return .object(vm.allocateForeign(byteBuffer, NativeByteBuffer(Data(count: count))))
        }
        register("\(byteBuffer).wrap([B)Ljava/nio/ByteBuffer;") { vm, args in
            return .object(vm.allocateForeign(byteBuffer, NativeByteBuffer(vm.byteArrayData(vm.handle(args, 0)))))
        }
        register("\(byteBuffer).wrap([BII)Ljava/nio/ByteBuffer;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else {
                return .object(vm.allocateForeign(byteBuffer, NativeByteBuffer(Data())))
            }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.allocateForeign(byteBuffer, NativeByteBuffer(data)))
        }
        let charBuffer = "java.nio.CharBuffer"
        register("\(charBuffer).allocate(I)Ljava/nio/CharBuffer;") { vm, args in
            let count = max(Int(vm.int(args, 0)), 0)
            return .object(vm.allocateForeign(charBuffer, NativeCoverageCharBuffer(String(repeating: " ", count: count))))
        }
        register("\(charBuffer).wrap(Ljava/lang/CharSequence;II)Ljava/nio/CharBuffer;") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 0))
            return .object(vm.allocateForeign(charBuffer, NativeCoverageCharBuffer(text)))
        }
        register("\(charBuffer).wrap(Ljava/lang/CharSequence;)Ljava/nio/CharBuffer;") { vm, args in
            .object(vm.allocateForeign(charBuffer, NativeCoverageCharBuffer(vm.broadSequenceText(vm.handle(args, 0)))))
        }
        register("\(charBuffer).wrap([C)Ljava/nio/CharBuffer;") { vm, args in
            .object(vm.allocateForeign(charBuffer, NativeCoverageCharBuffer(vm.javaCharArray(vm.handle(args, 0)))))
        }
        register("\(charBuffer).wrap([CII)Ljava/nio/CharBuffer;") { vm, args in
            .object(vm.allocateForeign(charBuffer, NativeCoverageCharBuffer(vm.javaCharArray(vm.handle(args, 0), from: Int(vm.int(args, 1)), to: Int(vm.int(args, 1)) + Int(vm.int(args, 2))))))
        }
        register("\(charBuffer).toString()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeCoverageCharBuffer.self)?.text ?? ""))
        }
        register("\(charBuffer).length()I") { vm, args in
            .int(Int32(vm.payload(at: vm.handle(args, 0), as: NativeCoverageCharBuffer.self)?.text.count ?? 0))
        }

        let arrays = "java.util.Arrays"
        for type in ["[B", "[C", "[D", "[F", "[J", "[S", "[I"] {
            register("\(arrays).binarySearch(\(type)\(String(type.dropFirst())))I") { vm, args in
                guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .int(-1) }
                let key = vm.int(args, 1)
                if type == "[D" {
                    let target = vm.double(args, 1)
                    for index in 0..<array.count {
                        let offset = index * 2
                        let bits = UInt64(array.words[offset]) | UInt64(array.words[offset + 1]) << 32
                        if Double(bitPattern: bits) == target { return .int(Int32(index)) }
                    }
                    return .int(-1)
                }
                if type == "[J" {
                    let target = vm.long(args, 1)
                    for index in 0..<array.count {
                        let offset = index * 2
                        let bits = UInt64(array.words[offset]) | UInt64(array.words[offset + 1]) << 32
                        if Int64(bitPattern: bits) == target { return .int(Int32(index)) }
                    }
                    return .int(-1)
                }
                if type == "[F" {
                    let target = Float(bitPattern: UInt32(bitPattern: key))
                    for index in 0..<array.count where Float(bitPattern: array.words[index]) == target {
                        return .int(Int32(index))
                    }
                    return .int(-1)
                }
                for index in 0..<array.words.count where Int32(bitPattern: array.words[index]) == key {
                    return .int(Int32(index))
                }
                return .int(-1)
            }
        }
        register("\(arrays).binarySearch([Ljava/lang/Object;Ljava/lang/Object;)I") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .int(-1) }
            let target = vm.handle(args, 1)
            for (index, item) in array.words.enumerated() where vm.javaObjectsEqual(item, target) {
                return .int(Int32(index))
            }
            return .int(-1)
        }
        register("\(arrays).copyOf([Ljava/lang/Object;ILjava/lang/Class;)[Ljava/lang/Object;") { vm, args in
            let length = max(Int(vm.int(args, 1)), 0)
            let count = Int(vm.int(args, 2))
            var words: [UInt32] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 0)) { words = array.words }
            var result = [UInt32](repeating: 0, count: length)
            for index in 0..<min(min(length, words.count), count) { result[index] = words[index] }
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Object;", words: result))))
        }

        register("kotlin.ranges.LongRange.<init>(JJ)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("LongRange.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeLongRange(first: vm.long(args, 1), last: vm.long(args, 3))
            return .void
        }
        register("kotlin.random.RandomKt.Random(I)Lkotlin/random/Random;") { vm, args in
            .object(vm.allocateForeign("kotlin.random.Random", NativeRandom(seed: Int64(vm.int(args, 0)))))
        }
        register("kotlin.random.RandomKt.Random(J)Lkotlin/random/Random;") { vm, args in
            .object(vm.allocateForeign("kotlin.random.Random", NativeRandom(seed: vm.long(args, 0))))
        }
        register("kotlin.text.CharsKt.digitToChar(I)C") { vm, args in
            let digit = Int(vm.int(args, 0))
            guard digit >= 0, digit < 36 else {
                throw InterpreterError.javaException("IllegalArgumentException: invalid digit $digit")
            }
            let scalar: UInt16
            if digit < 10 { scalar = UInt16(48 + digit) } else { scalar = UInt16(65 + digit - 10) }
            return .int(Int32(scalar))
        }
        register("kotlin.text.CharsKt.digitToIntOrNull(CI)Ljava/lang/Integer;") { vm, args in
            let unit = UInt16(truncatingIfNeeded: vm.int(args, 0))
            let radix = Int(vm.int(args, 1))
            guard let scalar = Unicode.Scalar(unit), let digit = Int(String(Character(scalar)), radix: radix), digit < radix else {
                return .object(0)
            }
            return .object(vm.boxedInt(Int32(digit)))
        }
        register("kotlin.text.UStringsKt.toString-JSWoG40(JI)Ljava/lang/String;") { vm, args in
            let value = UInt64(bitPattern: vm.long(args, 0))
            let radix = Int(vm.int(args, 2))
            return .object(vm.stringHandle(String(value, radix: max(2, min(radix, 36)))))
        }
        register("kotlin.UByte.constructor-impl(B)B") { vm, args in .int(vm.int(args, 0) & 0xFF) }
        register("kotlin.time.TimeSource$Monotonic$ValueTimeMark.minus-6eNON_k(JJ)J") { vm, args in
            .long(vm.long(args, 0) &- vm.long(args, 2))
        }
        register("kotlin.time.TimeSource$Monotonic$ValueTimeMark.compareTo-6eNON_k(JJ)I") { vm, args in
            let left = vm.long(args, 0)
            let right = vm.long(args, 2)
            return .int(left == right ? 0 : (left < right ? -1 : 1))
        }
        register("kotlin.time.TimeSource$Monotonic.markNow-6eNON_k()J") { _, _ in
            .long(Int64(Date().timeIntervalSince1970 * 1_000_000_000))
        }
        register("kotlin.coroutines.AbstractCoroutineContextElement.<init>(Lkotlin/coroutines/CoroutineContext$Key;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AbstractCoroutineContextElement.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("kotlin.coroutines.jvm.internal.RestrictedSuspendLambda.<init>(ILkotlin/coroutines/Continuation;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("RestrictedSuspendLambda.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("kotlin.ExceptionsKt.stackTraceToString(Ljava/lang/Throwable;)Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeThrowable.self)?.message ?? ""))
        }
        register("kotlin.jvm.internal.MagicApiIntrinsics.voidMagicApiCall(Ljava/lang/Object;)V") { _, _ in .void }
        register("kotlin.jvm.internal.CollectionToArray.toArray(Ljava/util/Collection;)[Ljava/lang/Object;") { vm, args in
            .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Object;", words: vm.broadItems(args, 0)))))
        }
        register("kotlin.jvm.internal.CollectionToArray.toArray(Ljava/util/Collection;[Ljava/lang/Object;)[Ljava/lang/Object;") { vm, args in
            let items = vm.broadItems(args, 0)
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)), array.words.count == items.count {
                for index in 0..<items.count { array.words[index] = items[index] }
                return .object(vm.handle(args, 1))
            }
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Object;", words: items))))
        }
        register("kotlin.comparisons.ComparisonsKt.then(Ljava/util/Comparator;Ljava/util/Comparator;)Ljava/util/Comparator;") { vm, args in
            .object(vm.allocateForeign("kotlin.comparisons.ComparatorChain", NativeCoverageComparatorChain(vm.handle(args, 0), vm.handle(args, 1))))
        }
        register("kotlin.comparisons.ComparatorChain.compare(Ljava/lang/Object;Ljava/lang/Object;)I") { vm, args in
            guard let chain = vm.payload(at: vm.handle(args, 0), as: NativeCoverageComparatorChain.self) else { return .int(0) }
            let order = vm.javaCompareHandles(vm.handle(args, 1), vm.handle(args, 2), comparator: chain.first)
            if order != 0 { return .int(order) }
            return .int(vm.javaCompareHandles(vm.handle(args, 1), vm.handle(args, 2), comparator: chain.second))
        }
        register("kotlin.text.jdk8.RegexExtensionsJDK8Kt.get(Lkotlin/text/MatchGroupCollection;Ljava/lang/String;)Lkotlin/text/MatchGroup;") { vm, _ in
            .object(vm.runtimeInstance("kotlin.text.MatchGroup"))
        }
        register("kotlin.io.encoding.Base64.decode$default(Lkotlin/io/encoding/Base64;Ljava/lang/CharSequence;IIILjava/lang/Object;)[B") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 1))
            var normalized = text.filter { !$0.isWhitespace }
            let padding = (4 - normalized.count % 4) % 4
            if padding > 0 { normalized += String(repeating: "=", count: padding) }
            let data = Data(base64Encoded: normalized, options: .ignoreUnknownCharacters) ?? Data()
            return .object(vm.byteArray(data))
        }
        register("kotlin.io.encoding.Base64.encode$default(Lkotlin/io/encoding/Base64;[BIIILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .object(vm.stringHandle("")) }
            let mask = Int(vm.int(args, 4))
            let offset = (mask & 2) != 0 ? 0 : Int(vm.int(args, 2))
            let length = (mask & 4) != 0 ? array.words.count - offset : Int(vm.int(args, 3))
            let start = min(max(offset, 0), array.words.count)
            let end = min(start + max(length, 0), array.words.count)
            let data = Data(array.words[start..<end].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.stringHandle(data.base64EncodedString()))
        }
        register("kotlin.io.encoding.Base64.Default.decode(Ljava/lang/CharSequence;II)[B") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 1))
            let data = Data(base64Encoded: text, options: .ignoreUnknownCharacters) ?? Data()
            return .object(vm.byteArray(data))
        }
        register("kotlin.io.encoding.Base64.Default.encode([BII)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else { return .object(vm.stringHandle("")) }
            let data = Data(array.words.map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.stringHandle(data.base64EncodedString()))
        }

        let serializers = "kotlinx.serialization.descriptors.SerialDescriptorsKt"
        register("\(serializers).PrimitiveSerialDescriptor(Ljava/lang/String;Lkotlinx/serialization/descriptors/PrimitiveKind;)Lkotlinx/serialization/descriptors/SerialDescriptor;") { vm, args in
            let descriptor = NativeSerialDescriptor(name: vm.text(args, 0))
            descriptor.kind = 3
            return .object(vm.allocateForeign("kotlinx.serialization.descriptors.SerialDescriptor", descriptor))
        }
        register("kotlinx.serialization.json.JvmStreamsKt.decodeFromStream(Lkotlinx/serialization/json/Json;Lkotlinx/serialization/DeserializationStrategy;Ljava/io/InputStream;)Ljava/lang/Object;") { vm, args in
            let data: Data
            if let source = vm.payload(at: vm.handle(args, 2), as: NativeSource.self) {
                data = source.remaining
            } else {
                data = Data()
            }
            let text = String(decoding: data, as: UTF8.self)
            let element = (try? vm.jsonHandle(fromText: text)) ?? vm.jsonNullHandle()
            if let outcome = try? vm.call(
                method: "deserialize",
                descriptor: "(Lkotlinx/serialization/encoding/Decoder;)Ljava/lang/Object;",
                on: vm.handle(args, 1),
                arguments: [.object(element)]
            ) {
                return outcome.value
            }
            return .object(0)
        }
        register("kotlin.jdk7.AutoCloseableKt.closeFinally(Ljava/lang/AutoCloseable;Ljava/lang/Throwable;)V") { vm, args in
            let handle = vm.handle(args, 0)
            if handle != 0 { _ = try? vm.call(method: "close", descriptor: "()V", on: handle) }
            return .void
        }

        let okhttp = "okhttp3"
        register("\(okhttp).RequestBody$Companion.create$default(Lokhttp3/RequestBody$Companion;Ljava/lang/String;Lokhttp3/MediaType;ILjava/lang/Object;)Lokhttp3/RequestBody;") { vm, args in
            let data = Data(vm.text(args, 1).utf8)
            let type = vm.payload(at: vm.handle(args, 2), as: String.self)
            return .object(vm.allocateForeign("okhttp3.RequestBody", NativeRequestBody(data, contentType: type)))
        }
        register("\(okhttp).ResponseBody.create$default(Lokhttp3/ResponseBody$Companion;Ljava/lang/String;Lokhttp3/MediaType;ILjava/lang/Object;)Lokhttp3/ResponseBody;") { vm, args in
            .object(vm.allocateForeign("okhttp3.ResponseBody", Data(vm.text(args, 1).utf8)))
        }
        register("org.json.JSONTokener.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("JSONTokener.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.text(args, 1)
            return .void
        }
        register("org.jsoup.nodes.Document.createShell(Ljava/lang/String;)Lorg/jsoup/nodes/Document;") { vm, args in
            let html = "<html><head></head><body></body></html>"
            return .object(vm.documentHandle(HtmlParser.parse(html), baseUri: vm.text(args, 0)))
        }
        register("java.util.NoSuchElementException.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("NoSuchElementException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("java.nio.file.NoSuchFileException.<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("NoSuchFileException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("java.util.stream.Stream.empty()Ljava/util/stream/Stream;") { vm, _ in
            .object(vm.streamHandle([]))
        }
        register("java.util.stream.Stream.of(Ljava/lang/Object;)Ljava/util/stream/Stream;") { vm, args in
            .object(vm.streamHandle([vm.handle(args, 0)]))
        }
        register("java.util.stream.IntStream.rangeClosed(II)Ljava/util/stream/IntStream;") { vm, args in
            let start = vm.int(args, 0)
            let end = vm.int(args, 1)
            let values = start <= end ? Array(start...end) : []
            return .object(vm.allocateForeign("java.util.stream.IntStream", NativeIntStream(values)))
        }
        register("java.util.stream.StreamSupport.stream(Ljava/util/function/Supplier;IZ)Ljava/util/stream/Stream;") { vm, args in
            .object(vm.streamHandle([]))
        }
        register("java.util.Spliterators.spliteratorUnknownSize(Ljava/util/Iterator;I)Ljava/util/Spliterator;") { vm, args in
            .object(vm.allocateForeign("java.util.Spliterator", NativeIterator([])))
        }
        register("java.util.Calendar.getInstance(Ljava/util/TimeZone;Ljava/util/Locale;)Ljava/util/Calendar;") { vm, _ in
            .object(vm.allocateForeign(
                "java.util.Calendar",
                NativeCalendar(millis: Int64(Date().timeIntervalSince1970 * 1000), zone: NativeZone("UTC", fixedSeconds: 0))
            ))
        }
        register("java.time.MonthDay.of(II)Ljava/time/MonthDay;") { vm, args in
            let month = vm.int(args, 0)
            let day = vm.int(args, 1)
            return .object(vm.allocateForeign("java.time.MonthDay", NativeBox(UInt32(bitPattern: (month << 16) | day))))
        }
        register("java.time.YearMonth.of(II)Ljava/time/YearMonth;") { vm, args in
            let year = vm.int(args, 0)
            let month = vm.int(args, 1)
            return .object(vm.allocateForeign("java.time.YearMonth", NativeBox(UInt32(bitPattern: (year << 8) | month))))
        }
        register("java.time.temporal.ChronoUnit.valueOf(Ljava/lang/String;)Ljava/time/temporal/ChronoUnit;") { vm, args in
            let names = ["NANOS", "MICROS", "MILLIS", "SECONDS", "MINUTES", "HOURS", "HALF_DAYS", "DAYS", "WEEKS", "MONTHS", "YEARS", "DECADES", "CENTURIES", "MILLENNIA"]
            let wanted = vm.text(args, 0)
            return .object(vm.enumConstant(owner: "java.time.temporal.ChronoUnit", names: names, wanted: wanted))
        }
    }

    // MARK: - Android extras

    private func installAndroidExtrasStandIns() {
        let typeface = "android.graphics.Typeface"
        register("\(typeface).createFromFile(Ljava/io/File;)Landroid/graphics/Typeface;") { vm, args in
            .object(vm.allocateForeign(typeface, vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""))
        }
        register("\(typeface).create(Landroid/graphics/Typeface;I)Landroid/graphics/Typeface;") { vm, args in
            .object(vm.allocateForeign(typeface, vm.handle(args, 0)))
        }
        register("android.os.ParcelFileDescriptor.open(Ljava/io/File;I)Landroid/os/ParcelFileDescriptor;") { vm, args in
            .object(vm.allocateForeign("android.os.ParcelFileDescriptor", vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""))
        }
        register("android.graphics.pdf.PdfRenderer.<init>(Landroid/os/ParcelFileDescriptor;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PdfRenderer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.media.ImageReader.newInstance(IIII)Landroid/media/ImageReader;") { vm, args in
            .object(vm.allocateForeign("android.media.ImageReader", NSNull()))
        }
        register("android.content.ClipData.newPlainText(Ljava/lang/CharSequence;Ljava/lang/CharSequence;)Landroid/content/ClipData;") { vm, args in
            .object(vm.allocateForeign("android.content.ClipData", vm.broadSequenceText(vm.handle(args, 1))))
        }
        register("android.view.MotionEvent.obtain(JJII[Landroid/view/MotionEvent$PointerProperties;[Landroid/view/MotionEvent$PointerCoords;IIFFIIII)Landroid/view/MotionEvent;") { vm, _ in
            .object(vm.allocateForeign("android.view.MotionEvent", NSNull()))
        }
        register("android.app.Presentation.<init>(Landroid/content/Context;Landroid/view/Display;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Presentation.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.graphics.ColorMatrix.<init>([F)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ColorMatrix.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.graphics.ColorMatrixColorFilter.<init>(Landroid/graphics/ColorMatrix;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ColorMatrixColorFilter.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.media.MediaCodecList.<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("MediaCodecList.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.graphics.RectF.<init>(Landroid/graphics/RectF;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("RectF.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        for owner in ["android.icu.text.BreakIterator", "android.icu.text.Collator", "android.icu.text.Normalizer2"] {
            register("\(owner).getInstance()L\(owner.replacingOccurrences(of: ".", with: "/"));") { vm, _ in
                .object(vm.allocateForeign(owner, NSNull()))
            }
            register("\(owner).getInstance(Ljava/util/Locale;)L\(owner.replacingOccurrences(of: ".", with: "/"));") { vm, _ in
                .object(vm.allocateForeign(owner, NSNull()))
            }
        }
        register("android.icu.text.BreakIterator.getCharacterInstance()Landroid/icu/text/BreakIterator;") { vm, _ in
            .object(vm.allocateForeign("android.icu.text.BreakIterator", NSNull()))
        }
        register("android.icu.text.BreakIterator.getWordInstance()Landroid/icu/text/BreakIterator;") { vm, _ in
            .object(vm.allocateForeign("android.icu.text.BreakIterator", NSNull()))
        }
        register("android.icu.text.Normalizer2.getNFKCCasefoldInstance()Landroid/icu/text/Normalizer2;") { vm, _ in
            .object(vm.allocateForeign("android.icu.text.Normalizer2", NSNull()))
        }
        register("android.icu.text.StringSearch.<init>(Ljava/lang/String;Ljava/text/CharacterIterator;Landroid/icu/text/RuleBasedCollator;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StringSearch.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.webkit.WebResourceResponse.<init>(Ljava/lang/String;Ljava/lang/String;Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("WebResourceResponse.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.graphics.BitmapFactory.Options.<init>()V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BitmapFactory.Options.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("android.graphics.Typeface.DEFAULT()Landroid/graphics/Typeface;") { vm, _ in
            .object(vm.allocateForeign("android.graphics.Typeface", ""))
        }
        libraryStaticFields["android.graphics.Typeface.DEFAULT"] = UInt64(allocateForeign("android.graphics.Typeface", ""))
        libraryStaticFields["android.graphics.Typeface.DEFAULT_BOLD"] = UInt64(allocateForeign("android.graphics.Typeface", ""))
        libraryStaticFields["android.graphics.Bitmap$Config.ARGB_8888"] = UInt64(enumConstant(owner: "android.graphics.Bitmap$Config", names: ["ALPHA_8", "RGB_565", "ARGB_4444", "ARGB_8888", "RGBA_F16", "HARDWARE"], wanted: "ARGB_8888"))
        libraryStaticFields["android.graphics.Color.WHITE"] = UInt64(0xFFFF_FFFF)
        libraryStaticFields["android.graphics.Color.BLACK"] = UInt64(0xFF00_0000)
        libraryStaticFields["android.graphics.Color.TRANSPARENT"] = 0
        for (owner, descriptor) in [
            ("android.view.Window", "(I)V"),
            ("android.view.Window", "(II)V"),
        ] {
            for method in ["setSoftInputMode", "setGravity"] {
                register("\(owner).\(method)\(descriptor)") { _, _ in .void }
            }
        }
        for method in ["setLayout(II)V", "setFlags(II)V", "addFlags(I)V", "clearFlags(I)V"] {
            register("android.view.Window.\(method)") { _, _ in .void }
        }
        for method in ["show()V", "dismiss()V", "setCancelable(Z)V", "setCanceledOnTouchOutside(Z)V", "setContentView(Landroid/view/View;)V", "setTitle(Ljava/lang/CharSequence;)V"] {
            register("android.app.Dialog.\(method)") { _, _ in .void }
        }
        register("android.view.View.setVisibility(I)V") { _, _ in .void }
        register("android.widget.TextView.setText(Ljava/lang/CharSequence;)V") { _, _ in .void }
        register("android.widget.TextView.getText()Landroid/text/Editable;") { vm, _ in
            .object(vm.allocateForeign("android.text.Editable", NativeStringBuilder()))
        }
        register("android.widget.EditText.getText()Landroid/text/Editable;") { vm, _ in
            .object(vm.allocateForeign("android.text.Editable", NativeStringBuilder()))
        }
        for owner in ["android.app.Activity", "android.app.Application", "android.content.ContextWrapper", "android.view.ContextThemeWrapper"] {
            for descriptor in ["(Landroid/content/Context;)V", "()V"] {
                register("\(owner).<init>\(descriptor)") { vm, args in
                    guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                    vm.foreign[vm.handle(args, 0)] = NSNull()
                    return .void
                }
            }
        }
    }

    // MARK: - Image decoders some extensions bundle

    private func installImageDecoderCoverageStandIns() {
        register("ca.mpreg.imagedecoder.ImageDecoder$Companion.open$default(Lca/mpreg/imagedecoder/ImageDecoder$Companion;Ljava/io/InputStream;ZILjava/lang/Object;)Lca/mpreg/imagedecoder/ImageDecoder;") { vm, args in
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.remaining ?? Data()
            let bitmap = vm.allocateForeign("android.graphics.Bitmap", NativeCoverageBitmap(data: data))
            return .object(vm.allocateForeign("ca.mpreg.imagedecoder.ImageDecoder", NativeCoverageImageDecoder(bitmap: bitmap)))
        }
        register("ca.mpreg.imagedecoder.ImageDecoder.decode()Landroid/graphics/Bitmap;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeCoverageImageDecoder.self)?.bitmap ?? 0)
        }
        register("ca.mpreg.imagedecoder.ImageDecoder.getWidth()I") { vm, args in
            guard let bitmap = vm.payload(at: vm.handle(args, 0), as: NativeCoverageImageDecoder.self)?.bitmap else { return .int(0) }
            return .int(vm.payload(at: bitmap, as: NativeCoverageBitmap.self)?.width ?? 0)
        }
        register("ca.mpreg.imagedecoder.ImageDecoder.getHeight()I") { vm, args in
            guard let bitmap = vm.payload(at: vm.handle(args, 0), as: NativeCoverageImageDecoder.self)?.bitmap else { return .int(0) }
            return .int(vm.payload(at: bitmap, as: NativeCoverageBitmap.self)?.height ?? 0)
        }
        register("tachiyomi.decoder.ImageDecoder$Companion.newInstance$default(Ltachiyomi/decoder/ImageDecoder$Companion;Ljava/io/InputStream;Z[BILjava/lang/Object;)Ltachiyomi/decoder/ImageDecoder;") { vm, args in
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.remaining ?? Data()
            let bitmap = vm.allocateForeign("android.graphics.Bitmap", NativeCoverageBitmap(data: data))
            return .object(vm.allocateForeign("tachiyomi.decoder.ImageDecoder", NativeCoverageImageDecoder(bitmap: bitmap)))
        }
        register("tachiyomi.decoder.ImageDecoder.decode$default(Ltachiyomi/decoder/ImageDecoder;Landroid/graphics/Rect;IILjava/lang/Object;)Landroid/graphics/Bitmap;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeCoverageImageDecoder.self)?.bitmap ?? 0)
        }
        register("tachiyomi.decoder.ImageDecoder.decode$default(Ltachiyomi/decoder/ImageDecoder;IIILjava/lang/Object;)Landroid/graphics/Bitmap;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeCoverageImageDecoder.self)?.bitmap ?? 0)
        }
    }

    // MARK: - Desktop classes some extensions carry

    private func installDesktopCoverageStandIns() {
        for owner in [
            "javax.swing.JButton", "javax.swing.JLabel", "javax.swing.JMenu", "javax.swing.JMenuItem",
            "javax.swing.JCheckBoxMenuItem", "javax.swing.JRadioButtonMenuItem", "javax.swing.JDialog",
            "javax.swing.JFrame", "javax.swing.JInternalFrame",
        ] {
            for descriptor in ["()V", "(Ljava/lang/String;)V", "(Ljava/lang/String;I)V", "(Ljava/lang/String;Z)V", "(Ljava/awt/Frame;Ljava/lang/String;Z)V", "(Ljava/lang/String;ZZZZ)V"] {
                register("\(owner).<init>\(descriptor)") { vm, args in
                    guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                    vm.foreign[vm.handle(args, 0)] = NSNull()
                    return .void
                }
            }
        }
        for owner in ["javax.swing.JList", "javax.swing.JTable", "javax.swing.JTree"] {
            for descriptor in ["()V", "(Ljavax/swing/ListModel;)V", "(Ljavax/swing/table/TableModel;)V", "(Ljavax/swing/tree/TreeModel;)V"] {
                register("\(owner).<init>\(descriptor)") { vm, args in
                    guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                    vm.foreign[vm.handle(args, 0)] = NSNull()
                    return .void
                }
            }
        }
        for (owner, descriptor) in [
            ("javax.swing.JScrollPane", "(Ljava/awt/Component;)V"),
            ("javax.swing.JSplitPane", "(ILjava/awt/Component;Ljava/awt/Component;)V"),
            ("javax.swing.JTabbedPane", "(I)V"),
            ("javax.swing.BoxLayout", "(Ljava/awt/Container;I)V"),
            ("javax.swing.event.ChangeEvent", "(Ljava/lang/Object;)V"),
            ("java.awt.Color", "(III)V"),
            ("java.awt.Dimension", "(II)V"),
            ("java.awt.Point", "(II)V"),
            ("java.awt.Font", "(Ljava/lang/String;II)V"),
            ("java.beans.PropertyChangeEvent", "(Ljava/lang/Object;Ljava/lang/String;Ljava/lang/Object;Ljava/lang/Object;)V"),
            ("java.beans.PropertyChangeSupport", "(Ljava/lang/Object;)V"),
            ("javax.xml.transform.dom.DOMSource", "(Lorg/w3c/dom/Node;)V"),
            ("javax.xml.transform.stream.StreamResult", "(Ljava/io/Writer;)V"),
            ("org.xml.sax.InputSource", "(Ljava/io/Reader;)V"),
        ] {
            register("\(owner).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NSNull()
                return .void
            }
        }
        register("java.awt.Toolkit.getDefaultToolkit()Ljava/awt/Toolkit;") { vm, _ in
            .object(vm.allocateForeign("java.awt.Toolkit", NSNull()))
        }
        register("java.beans.Introspector.getBeanInfo(Ljava/lang/Class;Ljava/lang/Class;)Ljava/beans/BeanInfo;") { vm, _ in
            .object(vm.allocateForeign("java.beans.BeanInfo", NSNull()))
        }
        register("javax.swing.BorderFactory.createEmptyBorder(IIII)Ljavax/swing/border/Border;") { vm, _ in
            .object(vm.allocateForeign("javax.swing.border.Border", NSNull()))
        }
        register("javax.swing.Box.createHorizontalGlue()Ljava/awt/Component;") { vm, _ in
            .object(vm.allocateForeign("javax.swing.Box$Filler", NSNull()))
        }
        register("javax.swing.Box.createRigidArea(Ljava/awt/Dimension;)Ljava/awt/Component;") { vm, _ in
            .object(vm.allocateForeign("javax.swing.Box$Filler", NSNull()))
        }
        register("javax.swing.JOptionPane.showInputDialog(Ljava/awt/Component;Ljava/lang/Object;Ljava/lang/String;ILjavax/swing/Icon;[Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;") { vm, _ in
            .object(vm.stringHandle(""))
        }
        register("javax.swing.JOptionPane.showMessageDialog(Ljava/awt/Component;Ljava/lang/Object;Ljava/lang/String;I)V") { _, _ in .void }
        register("javax.swing.KeyStroke.getKeyStroke(II)Ljavax/swing/KeyStroke;") { vm, _ in
            .object(vm.allocateForeign("javax.swing.KeyStroke", NSNull()))
        }
        register("javax.swing.LookAndFeel.installColorsAndFont(Ljavax/swing/JComponent;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V") { _, _ in .void }
        register("javax.swing.SwingUtilities.invokeLater(Ljava/lang/Runnable;)V") { vm, args in
            let runnable = vm.handle(args, 0)
            if runnable != 0 { _ = try? vm.call(method: "run", descriptor: "()V", on: runnable) }
            return .void
        }
        register("javax.swing.SwingUtilities.isEventDispatchThread()Z") { _, _ in .int(1) }
        register("javax.swing.SwingUtilities.updateComponentTreeUI(Ljava/awt/Component;)V") { _, _ in .void }
        register("javax.swing.UIManager.getColor(Ljava/lang/Object;)Ljava/awt/Color;") { vm, _ in
            .object(vm.allocateForeign("java.awt.Color", NSNull()))
        }
        register("javax.swing.UIManager.getFont(Ljava/lang/Object;)Ljava/awt/Font;") { vm, _ in
            .object(vm.allocateForeign("java.awt.Font", NSNull()))
        }
        register("javax.swing.UIManager.setLookAndFeel(Ljava/lang/String;)V") { _, _ in .void }
        register("javax.swing.tree.DefaultTreeSelectionModel.resetRowSelection()V") { _, _ in .void }
        for method in [
            "setVisible(Z)V", "dispose()V", "setEnabled(Z)V", "setModel(Ljavax/swing/table/TableModel;)V",
            "setRowHeight(I)V", "updateUI()V", "paint(Ljava/awt/Graphics;)V", "setBounds(IIII)V",
            "select(II)V", "show(Ljava/awt/Component;II)V",
        ] {
            for owner in ["javax.swing.JFrame", "javax.swing.JInternalFrame", "javax.swing.JTable", "javax.swing.JTree", "javax.swing.JPanel", "javax.swing.JTextArea", "javax.swing.JPopupMenu"] {
                register("\(owner).\(method)") { _, _ in .void }
            }
        }
        register("javax.xml.parsers.DocumentBuilderFactory.newInstance()Ljavax/xml/parsers/DocumentBuilderFactory;") { vm, _ in
            .object(vm.allocateForeign("javax.xml.parsers.DocumentBuilderFactory", NSNull()))
        }
        register("javax.xml.transform.TransformerFactory.newInstance()Ljavax/xml/transform/TransformerFactory;") { vm, _ in
            .object(vm.allocateForeign("javax.xml.transform.TransformerFactory", NSNull()))
        }
    }

    // MARK: - The last references a full sweep still finds

    private func installLastMinuteCoverageStandIns() {
        register("java.util.zip.InflaterInputStream.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("InflaterInputStream.<init>") }
            let input = vm.stream(args, 1, "InflaterInputStream.<init>").remaining
            let output = (try? vm.coverageInflate(input, nowrap: false)) ?? input
            vm.foreign[vm.handle(args, 0)] = NativeSource(output)
            return .void
        }
        register("java.util.zip.ZipInputStream.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ZipInputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.stream(args, 1, "ZipInputStream.<init>")
            return .void
        }
        register("java.io.SequenceInputStream.<init>(Ljava/io/InputStream;Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SequenceInputStream.<init>") }
            let first = vm.stream(args, 1, "SequenceInputStream").remaining
            let second = vm.stream(args, 2, "SequenceInputStream").remaining
            vm.foreign[vm.handle(args, 0)] = NativeSource(first + second)
            return .void
        }
        register("java.io.StringWriter.<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StringWriter.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeTextWriter(buffer: "")
            return .void
        }
        register("kotlin.collections.ArrayDeque.<init>(Ljava/util/Collection;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ArrayDeque.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeList(vm.elements(of: vm.handle(args, 1)) ?? [])
            return .void
        }
        register("java.util.concurrent.CopyOnWriteArrayList.<init>([Ljava/lang/Object;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("CopyOnWriteArrayList.<init>") }
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                vm.foreign[vm.handle(args, 0)] = NativeList(array.words)
            } else {
                vm.foreign[vm.handle(args, 0)] = NativeList()
            }
            return .void
        }
        register("kotlin.text.UStringsKt.toUInt(Ljava/lang/String;)I") { vm, args in
            .int(Int32(bitPattern: UInt32(vm.text(args, 0)) ?? 0))
        }
        register("kotlin.text.UStringsKt.toString-V7xB4Y4(II)Ljava/lang/String;") { vm, args in
            let value = UInt32(bitPattern: vm.int(args, 0))
            let radix = Int(vm.int(args, 1))
            return .object(vm.stringHandle(String(value, radix: max(2, min(radix, 36)))))
        }
        register("java.lang.Byte.toUnsignedLong(B)J") { vm, args in
            .long(Int64(UInt8(bitPattern: Int8(truncatingIfNeeded: vm.int(args, 0)))))
        }
        register("java.lang.Short.toUnsignedLong(S)J") { vm, args in
            .long(Int64(UInt16(truncatingIfNeeded: vm.int(args, 0))))
        }
        register("java.lang.ThreadLocal.withInitial(Ljava/util/function/Supplier;)Ljava/lang/ThreadLocal;") { vm, args in
            .object(vm.allocateForeign("java.lang.ThreadLocal", NativeCoverageThreadLocal(vm.handle(args, 0))))
        }
        register("java.lang.ThreadLocal.get()Ljava/lang/Object;") { vm, args in
            guard let local = vm.payload(at: vm.handle(args, 0), as: NativeCoverageThreadLocal.self) else { return .object(0) }
            if local.value == 0, local.supplier != 0 {
                if let outcome = try? vm.call(method: "get", descriptor: "()Ljava/lang/Object;", on: local.supplier) {
                    local.value = vm.runtimeHandle(outcome.value)
                }
            }
            return .object(local.value)
        }
        register("java.lang.ThreadLocal.set(Ljava/lang/Object;)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageThreadLocal.self)?.value = vm.handle(args, 1)
            return .void
        }
        register("java.lang.ThreadLocal.remove()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageThreadLocal.self)?.value = 0
            return .void
        }
        register("java.lang.invoke.MethodHandleProxies.asInterfaceInstance(Ljava/lang/Class;Ljava/lang/invoke/MethodHandle;)Ljava/lang/Object;") { vm, args in
            .object(vm.handle(args, 1))
        }
        register("java.lang.invoke.MethodHandles.lookup()Ljava/lang/invoke/MethodHandles$Lookup;") { vm, _ in
            .object(vm.allocateForeign("java.lang.invoke.MethodHandles$Lookup", NSNull()))
        }
        register("java.lang.invoke.VarHandle.fullFence()V") { _, _ in .void }
        register("java.security.DigestInputStream.<init>(Ljava/io/InputStream;Ljava/security/MessageDigest;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("DigestInputStream.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSource(vm.stream(args, 1, "DigestInputStream").remaining)
            return .void
        }
        register("java.security.KeyStore.getDefaultType()Ljava/lang/String;") { vm, _ in
            .object(vm.stringHandle("PKCS12"))
        }
        register("java.security.KeyStore.getInstance(Ljava/lang/String;)Ljava/security/KeyStore;") { vm, _ in
            .object(vm.allocateForeign("java.security.KeyStore", NSNull()))
        }
        register("java.security.Permission.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Permission.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.text(args, 1))
            return .void
        }
        register("java.security.Security.getProperty(Ljava/lang/String;)Ljava/lang/String;") { vm, _ in
            .object(0)
        }
        let dateFormat = "java.text.DateFormat"
        for method in ["getDateInstance", "getTimeInstance", "getDateTimeInstance"] {
            for descriptor in ["(ILjava/util/Locale;)Ljava/text/DateFormat;", "(I)Ljava/text/DateFormat;"] {
                register("\(dateFormat).\(method)\(descriptor)") { vm, _ in
                    let pattern = method == "getDateInstance" ? "MM/dd/yyyy" : (method == "getTimeInstance" ? "HH:mm:ss" : "MM/dd/yyyy HH:mm:ss")
                    return .object(vm.allocateForeign("java.text.SimpleDateFormat", NativeSimpleDateFormat(pattern: pattern)))
                }
            }
        }
        register("java.text.DateFormatSymbols.<init>(Ljava/util/Locale;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("DateFormatSymbols.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.text.DateFormatSymbols.getInstance(Ljava/util/Locale;)Ljava/text/DateFormatSymbols;") { vm, _ in
            .object(vm.allocateForeign("java.text.DateFormatSymbols", NSNull()))
        }
        register("java.text.DecimalFormatSymbols.getInstance(Ljava/util/Locale;)Ljava/text/DecimalFormatSymbols;") { vm, _ in
            .object(vm.allocateForeign("java.text.DecimalFormatSymbols", NSNull()))
        }
        register("java.text.ParseException.<init>(Ljava/lang/String;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ParseException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("java.text.StringCharacterIterator.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StringCharacterIterator.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.text(args, 1)
            return .void
        }
        register("java.time.Duration.of(JLjava/time/temporal/TemporalUnit;)Ljava/time/Duration;") { vm, args in
            let amount = vm.long(args, 0)
            let unit = vm.payload(at: vm.handle(args, 2), as: NativeEnum.self)?.name ?? "SECONDS"
            let factor: Int64
            switch unit {
            case "NANOS": factor = 1
            case "MICROS": factor = 1_000
            case "MILLIS": factor = 1_000_000
            case "SECONDS": factor = 1_000_000_000
            case "MINUTES": factor = 60_000_000_000
            case "HOURS": factor = 3_600_000_000_000
            case "DAYS": factor = 86_400_000_000_000
            default: factor = 1_000_000_000
            }
            return .object(vm.allocateForeign("java.time.Duration", NativeTimeDuration(nanos: amount &* factor)))
        }
        func instantMillis(_ vm: VirtualMachine, _ handle: UInt32) -> Int64 {
            if let temporal = vm.payload(at: handle, as: NativeTemporal.self) {
                return temporal.millis
            }
            if let box = vm.payload(at: handle, as: NativeBox.self) {
                return Int64(bitPattern: UInt64(box.bits)) &* 1000
            }
            return 0
        }
        register("java.time.LocalDateTime.ofInstant(Ljava/time/Instant;Ljava/time/ZoneId;)Ljava/time/LocalDateTime;") { vm, args in
            let millis = instantMillis(vm, vm.handle(args, 0))
            let fields = TimeMath.fields(fromMillis: millis, offsetSeconds: 0)
            return .object(vm.allocateForeign("java.time.LocalDateTime", NativeTemporal(kind: .dateTime, fields: fields)))
        }
        register("java.time.OffsetDateTime.ofInstant(Ljava/time/Instant;Ljava/time/ZoneId;)Ljava/time/OffsetDateTime;") { vm, args in
            let millis = instantMillis(vm, vm.handle(args, 0))
            let fields = TimeMath.fields(fromMillis: millis, offsetSeconds: 0)
            return .object(vm.allocateForeign(
                "java.time.OffsetDateTime",
                NativeTemporal(kind: .offsetDateTime, fields: fields, offsetSeconds: 0, epochMillis: millis)
            ))
        }
        register("java.time.ZonedDateTime.ofInstant(Ljava/time/Instant;Ljava/time/ZoneId;)Ljava/time/ZonedDateTime;") { vm, args in
            let millis = instantMillis(vm, vm.handle(args, 0))
            let fields = TimeMath.fields(fromMillis: millis, offsetSeconds: 0)
            return .object(vm.allocateForeign(
                "java.time.ZonedDateTime",
                NativeTemporal(kind: .zoned, fields: fields, zone: NativeZone("UTC", fixedSeconds: 0), offsetSeconds: 0, epochMillis: millis)
            ))
        }
        register("java.time.YearMonth.from(Ljava/time/temporal/TemporalAccessor;)Ljava/time/YearMonth;") { vm, args in
            let fields = vm.payload(at: vm.handle(args, 0), as: NativeTemporal.self)?.readableFields
            let year = Int32(fields?.year ?? 1970)
            let month = Int32(fields?.month ?? 1)
            return .object(vm.allocateForeign("java.time.YearMonth", NativeBox(UInt32(bitPattern: (year << 8) | month))))
        }
        register("java.time.YearMonth.now()Ljava/time/YearMonth;") { vm, _ in
            let fields = TimeMath.fields(fromMillis: Int64(Date().timeIntervalSince1970 * 1000), offsetSeconds: 0)
            return .object(vm.allocateForeign(
                "java.time.YearMonth",
                NativeBox(UInt32(bitPattern: (Int32(fields.year) << 8) | Int32(fields.month)))
            ))
        }
        register("java.util.ServiceLoader.load(Ljava/lang/Class;Ljava/lang/ClassLoader;)Ljava/util/ServiceLoader;") { vm, _ in
            .object(vm.allocateForeign("java.util.ServiceLoader", NativeCoverageIterator([])))
        }
        register("java.util.Spliterators$AbstractSpliterator.<init>(JI)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AbstractSpliterator.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageIterator([])
            return .void
        }
        register("java.util.StringJoiner.<init>(Ljava/lang/CharSequence;Ljava/lang/CharSequence;Ljava/lang/CharSequence;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StringJoiner.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeStringJoiner(
                vm.broadSequenceText(vm.handle(args, 1)),
                vm.broadSequenceText(vm.handle(args, 2)),
                vm.broadSequenceText(vm.handle(args, 3))
            )
            return .void
        }
        register("java.util.StringJoiner.add(Ljava/lang/CharSequence;)Ljava/util/StringJoiner;") { vm, args in
            if let joiner = vm.payload(at: vm.handle(args, 0), as: NativeStringJoiner.self) {
                let value = vm.broadSequenceText(vm.handle(args, 1))
                if joiner.text == joiner.prefix {
                    joiner.text += value
                } else {
                    joiner.text += joiner.delimiter + value
                }
            }
            return .object(vm.handle(args, 0))
        }
        register("java.util.StringJoiner.toString()Ljava/lang/String;") { vm, args in
            let joiner = vm.payload(at: vm.handle(args, 0), as: NativeStringJoiner.self)
            return .object(vm.stringHandle((joiner?.text ?? "") + (joiner?.suffix ?? "")))
        }
        register("java.util.StringJoiner.length()I") { vm, args in
            let joiner = vm.payload(at: vm.handle(args, 0), as: NativeStringJoiner.self)
            return .int(Int32((joiner?.text.count ?? 0) + (joiner?.suffix.count ?? 0)))
        }
        register("java.util.TimeZone.getAvailableIDs()[Ljava/lang/String;") { vm, _ in
            .object(vm.javaStringArray(TimeZone.knownTimeZoneIdentifiers))
        }
        register("java.util.concurrent.ScheduledThreadPoolExecutor.<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ScheduledThreadPoolExecutor.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.util.concurrent.ThreadPoolExecutor.<init>(IIJLjava/util/concurrent/TimeUnit;Ljava/util/concurrent/BlockingQueue;Ljava/util/concurrent/ThreadFactory;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ThreadPoolExecutor.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        let ai = "java.util.concurrent.atomic.AtomicIntegerArray"
        register("\(ai).<init>([I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AtomicIntegerArray.<init>") }
            var words: [UInt32] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) { words = array.words }
            vm.foreign[vm.handle(args, 0)] = NativeList(words.map { vm.boxedInt(Int32(bitPattern: $0)) })
            return .void
        }
        register("\(ai).length()I") { vm, args in
            .int(Int32((vm.payload(at: vm.handle(args, 0), as: NativeList.self)?.items.count) ?? 0))
        }
        register("\(ai).get(I)I") { vm, args in
            let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self)?.items ?? []
            let index = Int(vm.int(args, 1))
            return .int(index >= 0 && index < list.count ? vm.intOf(list[index]) : 0)
        }
        register("\(ai).set(II)V") { vm, args in
            if let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self) {
                let index = Int(vm.int(args, 1))
                if index >= 0, index < list.items.count { list.items[index] = vm.boxedInt(vm.int(args, 2)) }
            }
            return .void
        }
        let al = "java.util.concurrent.atomic.AtomicLongArray"
        register("\(al).<init>([J)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AtomicLongArray.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeList()
            return .void
        }
        for (owner, descriptor) in [
            ("java.util.concurrent.atomic.AtomicIntegerFieldUpdater", "(Ljava/lang/Class;Ljava/lang/String;)Ljava/util/concurrent/atomic/AtomicIntegerFieldUpdater;"),
            ("java.util.concurrent.atomic.AtomicLongFieldUpdater", "(Ljava/lang/Class;Ljava/lang/String;)Ljava/util/concurrent/atomic/AtomicLongFieldUpdater;"),
        ] {
            register("\(owner).newUpdater\(descriptor)") { vm, _ in
                .object(vm.allocateForeign(owner, NSNull()))
            }
        }
        let ar = "java.util.concurrent.atomic.AtomicReferenceArray"
        for descriptor in ["(I)V", "([Ljava/lang/Object;)V"] {
            register("\(ar).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AtomicReferenceArray.<init>") }
                if descriptor.hasPrefix("(["), case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                    vm.foreign[vm.handle(args, 0)] = NativeList(array.words)
                } else {
                    let count = descriptor == "(I)V" ? max(Int(vm.int(args, 1)), 0) : 0
                    vm.foreign[vm.handle(args, 0)] = NativeList([UInt32](repeating: 0, count: count))
                }
                return .void
            }
        }
        let locks = "java.util.concurrent.locks.LockSupport"
        for descriptor in ["(J)V", "(Ljava/lang/Object;J)V"] {
            register("\(locks).parkNanos\(descriptor)") { _, _ in .void }
        }
        register("\(locks).unpark(Ljava/lang/Thread;)V") { _, _ in .void }
        register("java.util.function.Function.identity()Ljava/util/function/Function;") { vm, _ in
            .object(vm.allocateForeign("java.util.function.Function", NSNull()))
        }
        register("java.util.function.Function.apply(Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            .object(vm.handle(args, 1))
        }
        register("java.util.stream.IntStream.range(II)Ljava/util/stream/IntStream;") { vm, args in
            let start = vm.int(args, 0)
            let end = vm.int(args, 1)
            let values = start < end ? Array(start..<end) : []
            return .object(vm.allocateForeign("java.util.stream.IntStream", NativeIntStream(values)))
        }
        register("java.util.stream.Stream.of([Ljava/lang/Object;)Ljava/util/stream/Stream;") { vm, args in
            var items: [UInt32] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 0)) { items = array.words }
            return .object(vm.streamHandle(items))
        }
        register("java.util.stream.StreamSupport.stream(Ljava/util/Spliterator;Z)Ljava/util/stream/Stream;") { vm, _ in
            .object(vm.streamHandle([]))
        }
        register("javax.el.BeanELResolver.<init>(Z)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BeanELResolver.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("javax.el.ExpressionFactory.newInstance()Ljavax/el/ExpressionFactory;") { vm, _ in
            .object(vm.allocateForeign("javax.el.ExpressionFactory", NSNull()))
        }
        register("javax.net.ssl.SNIHostName.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SNIHostName.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("javax.net.ssl.SSLHandshakeException.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SSLHandshakeException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("javax.net.ssl.TrustManagerFactory.getDefaultAlgorithm()Ljava/lang/String;") { vm, _ in
            .object(vm.stringHandle("PKIX"))
        }
        register("javax.net.ssl.TrustManagerFactory.getInstance(Ljava/lang/String;)Ljavax/net/ssl/TrustManagerFactory;") { vm, _ in
            .object(vm.allocateForeign("javax.net.ssl.TrustManagerFactory", NSNull()))
        }
        register("javax.xml.xpath.XPathFactory.newInstance()Ljavax/xml/xpath/XPathFactory;") { vm, _ in
            .object(vm.allocateForeign("javax.xml.xpath.XPathFactory", NSNull()))
        }
        register("org.xml.sax.InputSource.<init>(Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("InputSource.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("kotlin.ExceptionsKt.addSuppressed(Ljava/lang/Throwable;Ljava/lang/Throwable;)V") { _, _ in .void }
        register("kotlin.NotImplementedError.<init>(Ljava/lang/String;ILkotlin/jvm/internal/DefaultConstructorMarker;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("NotImplementedError.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("kotlin.UIntArray.get-pVg5ArA([II)I") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .int(0) }
            let index = Int(vm.int(args, 1))
            return array.words.indices.contains(index) ? .int(Int32(bitPattern: array.words[index])) : .int(0)
        }
        register("kotlin.UIntArray.getSize-impl([I)I") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .int(0) }
            return .int(Int32(array.words.count))
        }
        register("kotlin.comparisons.ComparisonsKt.compareValuesBy(Ljava/lang/Object;Ljava/lang/Object;[Lkotlin/jvm/functions/Function1;)I") { vm, args in
            let left = vm.handle(args, 0)
            let right = vm.handle(args, 1)
            var selectors: [UInt32] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 2)) { selectors = array.words }
            for selector in selectors {
                let leftKey = vm.broadMapValue(selector, left)
                let rightKey = vm.broadMapValue(selector, right)
                let order = vm.javaDefaultCompare(leftKey, rightKey)
                if order != 0 { return .int(order) }
            }
            return .int(0)
        }
        register("kotlin.comparisons.ComparisonsKt.maxOf(I[I)I") { vm, args in
            var best = vm.int(args, 0)
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                for word in array.words { best = max(best, Int32(bitPattern: word)) }
            }
            return .int(best)
        }
        register("kotlin.coroutines.AbstractCoroutineContextKey.<init>(Lkotlin/coroutines/CoroutineContext$Key;Lkotlin/jvm/functions/Function1;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AbstractCoroutineContextKey.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        for owner in ["kotlin.coroutines.ContinuationInterceptor$DefaultImpls", "kotlin.coroutines.CoroutineContext$Element$DefaultImpls"] {
            register("\(owner).get(Lkotlin/coroutines/CoroutineContext$Element;Lkotlin/coroutines/CoroutineContext$Key;)Lkotlin/coroutines/CoroutineContext$Element;") { vm, _ in
                .object(0)
            }
            register("\(owner).get(Lkotlin/coroutines/ContinuationInterceptor;Lkotlin/coroutines/CoroutineContext$Key;)Lkotlin/coroutines/CoroutineContext$Element;") { vm, _ in
                .object(0)
            }
            register("\(owner).minusKey(Lkotlin/coroutines/CoroutineContext$Element;Lkotlin/coroutines/CoroutineContext$Key;)Lkotlin/coroutines/CoroutineContext;") { vm, args in
                .object(vm.handle(args, 0))
            }
            register("\(owner).minusKey(Lkotlin/coroutines/ContinuationInterceptor;Lkotlin/coroutines/CoroutineContext$Key;)Lkotlin/coroutines/CoroutineContext;") { vm, args in
                .object(vm.handle(args, 0))
            }
        }
        register("kotlin.coroutines.CoroutineContext$Element$DefaultImpls.fold(Lkotlin/coroutines/CoroutineContext$Element;Ljava/lang/Object;Lkotlin/jvm/functions/Function2;)Ljava/lang/Object;") { vm, args in
            let initial = vm.handle(args, 1)
            let operation = vm.handle(args, 2)
            if let outcome = try? vm.callLambda(operation, [.object(initial), .object(vm.handle(args, 0))]) {
                return outcome
            }
            return .object(initial)
        }
        register("kotlin.coroutines.CoroutineContext$Element$DefaultImpls.plus(Lkotlin/coroutines/CoroutineContext$Element;Lkotlin/coroutines/CoroutineContext;)Lkotlin/coroutines/CoroutineContext;") { vm, args in
            .object(vm.handle(args, 1) != 0 ? vm.handle(args, 1) : vm.handle(args, 0))
        }
        register("kotlin.coroutines.ContinuationKt.startCoroutine(Lkotlin/jvm/functions/Function2;Ljava/lang/Object;Lkotlin/coroutines/Continuation;)V") { vm, args in
            let block = vm.handle(args, 0)
            let receiver = vm.handle(args, 1)
            let completion = vm.handle(args, 2)
            _ = try? vm.call(
                method: "invoke",
                descriptor: "(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;",
                on: block,
                arguments: [.object(receiver), .object(completion)]
            )
            return .void
        }
        register("kotlin.coroutines.intrinsics.IntrinsicsKt.createCoroutineUnintercepted(Lkotlin/jvm/functions/Function2;Ljava/lang/Object;Lkotlin/coroutines/Continuation;)Lkotlin/coroutines/Continuation;") { vm, args in
            .object(vm.handle(args, 1) != 0 ? vm.handle(args, 1) : vm.handle(args, 0))
        }
        register("kotlin.coroutines.jvm.internal.DebugProbesKt.probeCoroutineCreated(Lkotlin/coroutines/Continuation;)Lkotlin/coroutines/Continuation;") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("kotlin.coroutines.jvm.internal.DebugProbesKt.probeCoroutineResumed(Lkotlin/coroutines/Continuation;)V") { _, _ in .void }
        register("kotlin.jvm.JvmClassMappingKt.getKotlinClass(Ljava/lang/Class;)Lkotlin/reflect/KClass;") { vm, args in
            .object(vm.allocateForeign("kotlin.reflect.KClass", NSNull()))
        }
        register("kotlin.jvm.internal.InlineMarker.finallyStart(I)V") { _, _ in .void }
        register("kotlin.jvm.internal.InlineMarker.finallyEnd(I)V") { _, _ in .void }
        register("kotlin.jvm.internal.MutablePropertyReference0Impl.<init>(Ljava/lang/Object;Ljava/lang/Class;Ljava/lang/String;Ljava/lang/String;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("MutablePropertyReference0Impl.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            if let index = vm.fieldReferenceIndex(owner: "kotlin.jvm.internal.MutablePropertyReference0Impl", name: "receiver") {
                try? vm.setField(index, on: vm.handle(args, 0), to: vm.handle(args, 1))
            }
            return .void
        }
        register("kotlin.jvm.internal.Reflection.nullableTypeOf(Ljava/lang/Class;)Lkotlin/reflect/KType;") { vm, args in
            let name = vm.className(ofClassHandle: vm.handle(args, 0))
            return .object(vm.allocateForeign("kotlin.reflect.KType", NativeKType(className: name)))
        }
        register("kotlin.ranges.RangesKt.coerceAtLeast(Ljava/lang/Comparable;Ljava/lang/Comparable;)Ljava/lang/Comparable;") { vm, args in
            let value = vm.handle(args, 0)
            let minimum = vm.handle(args, 1)
            return vm.javaDefaultCompare(value, minimum) < 0 ? .object(minimum) : .object(value)
        }
        register("kotlin.ranges.RangesKt.coerceIn(ILkotlin/ranges/ClosedRange;)I") { vm, args in
            let value = vm.int(args, 0)
            let range = vm.payload(at: vm.handle(args, 1), as: NativeRange.self)
            let first = range?.first ?? value
            let last = range?.last ?? value
            return .int(min(max(value, first), last))
        }
        register("kotlin.ranges.RangesKt.rangeUntil(Ljava/lang/Comparable;Ljava/lang/Comparable;)Lkotlin/ranges/OpenEndRange;") { vm, args in
            .object(vm.allocateForeign("kotlin.ranges.OpenEndRange", NativePair(vm.handle(args, 0), vm.handle(args, 1))))
        }
        register("kotlin.text.CharsKt.digitToIntOrNull(C)Ljava/lang/Integer;") { vm, args in
            let unit = UInt16(truncatingIfNeeded: vm.int(args, 0))
            guard let scalar = Unicode.Scalar(unit), let digit = Int(String(Character(scalar))) else { return .object(0) }
            return .object(vm.boxedInt(Int32(digit)))
        }
        register("kotlin.text.CharsKt.getCategory(C)Lkotlin/text/CharCategory;") { vm, args in
            let unit = UInt16(truncatingIfNeeded: vm.int(args, 0))
            let name: String
            if let scalar = Unicode.Scalar(unit) {
                switch scalar.properties.generalCategory {
                case .uppercaseLetter: name = "UPPERCASE_LETTER"
                case .lowercaseLetter: name = "LOWERCASE_LETTER"
                case .decimalNumber: name = "DECIMAL_DIGIT_NUMBER"
                case .spaceSeparator: name = "SPACE_SEPARATOR"
                default: name = "OTHER"
                }
            } else {
                name = "UNASSIGNED"
            }
            let names = ["UNASSIGNED", "UPPERCASE_LETTER", "LOWERCASE_LETTER", "DECIMAL_DIGIT_NUMBER", "SPACE_SEPARATOR", "OTHER"]
            return .object(vm.enumConstant(owner: "kotlin.text.CharCategory", names: names, wanted: name))
        }
        let hex = "kotlin.text.HexExtensionsKt"
        register("\(hex).toHexString$default([BIILkotlin/text/HexFormat;ILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(vm.stringHandle("")) }
            let mask = Int(vm.int(args, 4))
            let start = (mask & 1) != 0 ? 0 : Int(vm.int(args, 1))
            let end = (mask & 2) != 0 ? array.words.count : Int(vm.int(args, 2))
            let lower = min(max(start, 0), array.words.count)
            let upper = min(max(end, lower), array.words.count)
            let text = array.words[lower..<upper].map { String(format: "%02x", UInt8(truncatingIfNeeded: $0)) }.joined()
            return .object(vm.stringHandle(text))
        }
        register("\(hex).toHexString(BLkotlin/text/HexFormat;)Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(String(format: "%02x", UInt8(truncatingIfNeeded: vm.int(args, 0)))))
        }
        register("kotlin.text.StringsKt.iterator(Ljava/lang/CharSequence;)Lkotlin/collections/CharIterator;") { vm, args in
            let units = Array(vm.broadSequenceText(vm.handle(args, 0)).utf16)
            return .object(vm.allocateForeign("kotlin.collections.CharIterator", NativeCoverageIterator(units.map { vm.boxedInt(Int32($0)) })))
        }
        register("kotlin.collections.CharIterator.hasNext()Z") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageIterator.self) else { return .int(0) }
            return .int(iterator.position < iterator.items.count ? 1 : 0)
        }
        register("kotlin.collections.CharIterator.nextChar()C") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageIterator.self),
                  iterator.position < iterator.items.count else { return .int(0) }
            let value = iterator.items[iterator.position]
            iterator.position += 1
            return .int(vm.intOf(value))
        }
        register("kotlin.time.DurationKt.toDuration(DLkotlin/time/DurationUnit;)J") { vm, args in
            let value = vm.double(args, 0)
            let unit = vm.payload(at: vm.handle(args, 2), as: NativeEnum.self)?.name ?? "SECONDS"
            let factor: Double
            switch unit {
            case "NANOSECONDS": factor = 1
            case "MICROSECONDS": factor = 1_000
            case "MILLISECONDS": factor = 1_000_000
            case "SECONDS": factor = 1_000_000_000
            case "MINUTES": factor = 60_000_000_000
            case "HOURS": factor = 3_600_000_000_000
            default: factor = 1_000_000_000
            }
            let product = value * factor
            let clamped: Double
            if product.isNaN {
                clamped = 0
            } else if product >= 9_223_372_036_854_774_784.0 {
                clamped = 9_223_372_036_854_774_784.0
            } else if product <= -9_223_372_036_854_775_808.0 {
                clamped = -9_223_372_036_854_775_808.0
            } else {
                clamped = product
            }
            return .long(Int64(clamped))
        }
        for (name, passed) in [("hasPassedNow-impl", true), ("hasNotPassedNow-impl", false)] {
            register("kotlin.time.TimeSource$Monotonic$ValueTimeMark.\(name)(J)Z") { vm, args in
                _ = vm
                _ = args
                return .int(passed ? 1 : 0)
            }
        }
        register("kotlin.time.jdk8.InstantConversionsJDK8Kt.toJavaInstant(Lkotlin/time/Instant;)Ljava/time/Instant;") { vm, args in
            let source = vm.payload(at: vm.handle(args, 0), as: VirtualMachine.NativeInstant.self)
            let millis = (source?.seconds ?? 0) * 1000 + Int64((source?.nanoseconds ?? 0) / 1_000_000)
            return .object(vm.allocateForeign("java.time.Instant", NativeTemporal(kind: .instant, epochMillis: millis)))
        }
        register("kotlinx.coroutines.selects.SelectImplementation.<init>(Lkotlin/coroutines/CoroutineContext;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SelectImplementation.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("kotlinx.serialization.descriptors.SerialDescriptorsKt.buildClassSerialDescriptor$default(Ljava/lang/String;[Lkotlinx/serialization/descriptors/SerialDescriptor;Lkotlin/jvm/functions/Function1;ILjava/lang/Object;)Lkotlinx/serialization/descriptors/SerialDescriptor;") { vm, args in
            let descriptor = NativeSerialDescriptor(name: vm.text(args, 0))
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                for child in array.words where child != 0 {
                    let name = vm.payload(at: child, as: NativeSerialDescriptor.self)?.name ?? "element"
                    descriptor.addElement(name, optional: false, descriptor: child)
                }
            }
            return .object(vm.allocateForeign("kotlinx.serialization.descriptors.SerialDescriptor", descriptor))
        }
        let archive = "me.zhanghai.android.libarchive"
        for (owner, method, returnType) in [
            ("Archive", "readNew", "J"), ("Archive", "readNextHeader", "J"),
            ("ArchiveEntry", "pathname", "J"), ("Archive", "readOpenFileName", "V"),
        ] {
            _ = method
            _ = returnType
            _ = owner
        }
        for method in ["readDataIntoFd", "readOpenFileName", "setCharset"] {
            register("\(archive).Archive.\(method)\(method == "setCharset" ? "(J[B)V" : (method == "readDataIntoFd" ? "(JI)V" : "(J[BJ)V"))") { _, _ in .void }
        }
        register("\(archive).Archive.readFree(J)V") { _, _ in .void }
        register("\(archive).Archive.readNew()J") { _, _ in .long(1) }
        register("\(archive).Archive.readNextHeader(J)J") { _, _ in .long(0) }
        register("\(archive).Archive.readSupportFilterAll(J)V") { _, _ in .void }
        register("\(archive).Archive.readSupportFormatAll(J)V") { _, _ in .void }
        register("\(archive).ArchiveEntry.filetype(J)I") { _, _ in .int(0) }
        register("\(archive).ArchiveEntry.pathname(J)[B") { vm, _ in .object(vm.byteArray(Data())) }
            register("\(archive).ArchiveEntry.pathnameUtf8(J)Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("")) }
    }

    /// Forwards a call on a dynamic proxy to its InvocationHandler.
    func invokeCoverageProxy(
        _ proxy: NativeCoverageProxy,
        receiver: UInt32,
        owner: String,
        name: String,
        descriptor: String,
        argumentWords: [UInt32]
    ) throws -> RuntimeValue {
        let chars = Array(descriptor)
        var types: [String] = []
        var index = 0
        if index < chars.count, chars[index] == "(" { index += 1 }
        while index < chars.count, chars[index] != ")" {
            let start = index
            while index < chars.count, chars[index] == "[" { index += 1 }
            if index < chars.count, chars[index] == "L" {
                while index < chars.count, chars[index] != ";" { index += 1 }
                if index < chars.count { index += 1 }
            } else if index < chars.count {
                index += 1
            }
            types.append(String(chars[start..<min(index, chars.count)]))
        }
        if index < chars.count, chars[index] == ")" { index += 1 }
        let returnType = String(chars[index...])
        let parameters = String(chars[0..<min(index, chars.count)])

        var boxed: [UInt32] = []
        var word = 1
        func wordAt(_ position: Int) -> UInt32 {
            argumentWords.indices.contains(position) ? argumentWords[position] : 0
        }
        for type in types {
            switch type {
            case "Z", "B", "S", "I":
                boxed.append(boxedInt(Int32(bitPattern: wordAt(word))))
                word += 1
            case "C":
                boxed.append(allocateForeign("java.lang.Character", NativeBox(wordAt(word))))
                word += 1
            case "J":
                let low = wordAt(word)
                let high = wordAt(word + 1)
                boxed.append(boxedLong(Int64(bitPattern: UInt64(low) | UInt64(high) << 32)))
                word += 2
            case "D":
                let low = wordAt(word)
                let high = wordAt(word + 1)
                boxed.append(boxedDouble(Double(bitPattern: UInt64(low) | UInt64(high) << 32)))
                word += 2
            case "F":
                boxed.append(boxedFloat(Float(bitPattern: wordAt(word))))
                word += 1
            default:
                boxed.append(wordAt(word))
                word += 1
            }
        }
        let argsHandle = allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Object;", words: boxed)))
        let methodHandle = allocateForeign(
            "java.lang.reflect.Method",
            NativeReflectMethod(owner: owner, name: name, parameters: parameters, descriptor: descriptor)
        )

        var resultHandle: UInt32 = 0
        if proxy.handler != 0 {
            let outcome = try call(
                method: "invoke",
                descriptor: "(Ljava/lang/Object;Ljava/lang/reflect/Method;[Ljava/lang/Object;)Ljava/lang/Object;",
                on: proxy.handler,
                arguments: [.object(receiver), .object(methodHandle), .object(argsHandle)]
            )
            resultHandle = runtimeHandle(outcome.value)
        }
        switch returnType {
        case "V": return .void
        case "Z": return .int(boolOf(resultHandle) ? 1 : 0)
        case "B", "C", "S", "I": return .int(intOf(resultHandle))
        case "J": return .long(longOf(resultHandle))
        case "D": return .double(doubleOf(resultHandle))
        case "F": return .float(broadFloatValue(resultHandle))
        default: return .object(resultHandle)
        }
    }

    private func installFinalCoverageStandIns() {
        let listIteratorOwners = [
            "java.util.ArrayList", "java.util.List", "java.util.LinkedList", "java.util.Vector",
            "java.util.AbstractList", "java.util.concurrent.CopyOnWriteArrayList",
        ]
        for owner in listIteratorOwners {
            register("\(owner).listIterator()Ljava/util/ListIterator;") { vm, args in
                let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self)
                let array: HeapArray? = {
                    if case .array(let value)? = vm.object(at: vm.handle(args, 0)) { return value }
                    return nil
                }()
                return .object(vm.allocateForeign("java.util.ListIterator", NativeCoverageListIterator(list: list, array: array, position: 0)))
            }
            register("\(owner).listIterator(I)Ljava/util/ListIterator;") { vm, args in
                let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self)
                let array: HeapArray? = {
                    if case .array(let value)? = vm.object(at: vm.handle(args, 0)) { return value }
                    return nil
                }()
                let start = min(max(Int(vm.int(args, 1)), 0), list?.items.count ?? array?.words.count ?? 0)
                return .object(vm.allocateForeign("java.util.ListIterator", NativeCoverageListIterator(list: list, array: array, position: start)))
            }
        }
        let iteratorOwner = "java.util.ListIterator"
        register("\(iteratorOwner).hasNext()Z") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .int(0) }
            return .int(iterator.position < iterator.items.count ? 1 : 0)
        }
        register("\(iteratorOwner).next()Ljava/lang/Object;") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .object(0) }
            let items = iterator.items
            guard iterator.position < items.count else {
                throw InterpreterError.javaException("NoSuchElementException")
            }
            let item = items[iterator.position]
            iterator.position += 1
            return .object(item)
        }
        register("\(iteratorOwner).hasPrevious()Z") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .int(0) }
            return .int(iterator.position > 0 ? 1 : 0)
        }
        register("\(iteratorOwner).previous()Ljava/lang/Object;") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .object(0) }
            let items = iterator.items
            guard iterator.position > 0, iterator.position <= items.count else {
                throw InterpreterError.javaException("NoSuchElementException")
            }
            iterator.position -= 1
            return .object(items[iterator.position])
        }
        register("\(iteratorOwner).nextIndex()I") { vm, args in
            .int(Int32(vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self)?.position ?? 0))
        }
        register("\(iteratorOwner).previousIndex()I") { vm, args in
            .int(Int32((vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self)?.position ?? 1) - 1))
        }
        register("\(iteratorOwner).remove()V") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .void }
            var items = iterator.items
            let index = iterator.position - 1
            guard items.indices.contains(index) else { return .void }
            items.remove(at: index)
            iterator.position = index
            iterator.replaceItems(items)
            return .void
        }
        register("\(iteratorOwner).set(Ljava/lang/Object;)V") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .void }
            var items = iterator.items
            let index = iterator.position - 1
            if items.indices.contains(index) {
                items[index] = vm.handle(args, 1)
                iterator.replaceItems(items)
            }
            return .void
        }
        register("\(iteratorOwner).add(Ljava/lang/Object;)V") { vm, args in
            guard let iterator = vm.payload(at: vm.handle(args, 0), as: NativeCoverageListIterator.self) else { return .void }
            var items = iterator.items
            let index = min(max(iterator.position, 0), items.count)
            items.insert(vm.handle(args, 1), at: index)
            iterator.position = index + 1
            iterator.replaceItems(items)
            return .void
        }
        // The proxy helper is called from the interpreter for any method invoked on a
        // java.lang.reflect.Proxy instance.
        register("java.lang.reflect.Proxy.toString()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.describe(.object(vm.handle(args, 0)))))
        }
        register("java.lang.RuntimeException.printStackTrace(Ljava/io/PrintWriter;)V") { _, _ in .void }
        register("java.lang.SecurityManager.getClassContext()[Ljava/lang/Class;") { vm, _ in
            .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Class;", words: []))))
        }
        let visitor = "java.nio.file.SimpleFileVisitor"
        let fileVisitResult = ["CONTINUE", "TERMINATE", "SKIP_SUBTREE", "SKIP_SIBLINGS"]
        for descriptor in [
            "postVisitDirectory(Ljava/lang/Object;Ljava/io/IOException;)Ljava/nio/file/FileVisitResult;",
            "preVisitDirectory(Ljava/lang/Object;Ljava/nio/file/attribute/BasicFileAttributes;)Ljava/nio/file/FileVisitResult;",
            "visitFile(Ljava/lang/Object;Ljava/nio/file/attribute/BasicFileAttributes;)Ljava/nio/file/FileVisitResult;",
            "visitFileFailed(Ljava/lang/Object;Ljava/io/IOException;)Ljava/nio/file/FileVisitResult;",
        ] {
            register("\(visitor).\(descriptor)") { vm, _ in
                .object(vm.enumConstant(owner: "java.nio.file.FileVisitResult", names: fileVisitResult, wanted: "CONTINUE"))
            }
        }
        register("java.io.UncheckedIOException.<init>(Ljava/io/IOException;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("UncheckedIOException.<init>") }
            let cause = vm.handle(args, 1)
            let message = vm.payload(at: cause, as: NativeThrowable.self)?.message
                ?? vm.stringValue(of: cause)
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(message)
            return .void
        }
        register("java.lang.NoSuchMethodException.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("NoSuchMethodException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("java.text.DateFormat.getDateTimeInstance(IILjava/util/Locale;)Ljava/text/DateFormat;") { vm, _ in
            .object(vm.allocateForeign("java.text.SimpleDateFormat", NativeSimpleDateFormat(pattern: "MM/dd/yyyy HH:mm:ss")))
        }
        for (owner, descriptor, messageIndex) in [
            ("java.util.ServiceConfigurationError", "(Ljava/lang/String;Ljava/lang/Throwable;)V", 1),
            ("java.util.concurrent.ExecutionException", "(Ljava/lang/Throwable;)V", -1),
            ("java.util.concurrent.RejectedExecutionException", "(Ljava/lang/String;)V", 1),
            ("java.util.concurrent.TimeoutException", "(Ljava/lang/String;)V", 1),
        ] {
            register("\(owner).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                let message: String? = messageIndex > 0 && vm.handle(args, messageIndex) != 0
                    ? vm.stringValue(of: vm.handle(args, messageIndex))
                    : nil
                vm.foreign[vm.handle(args, 0)] = NativeThrowable(message)
                return .void
            }
        }
    }
}
