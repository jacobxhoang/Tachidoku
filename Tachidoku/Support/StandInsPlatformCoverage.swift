//
//  StandInsPlatformCoverage.swift
//  Tachidoku
//
//  The platform edges seen across the published extensions: kotlinx.serialization
//  interfaces and builders, coroutine helpers, OkHttp/Okio, jsoup, Android views
//  and graphics, NanoHTTPD, and the remaining java.util utilities.
//

import Foundation
import CryptoKit
import CoreGraphics
import ImageIO

final class NativeCoverageBitmap {
    let cgImage: CGImage?
    let data: Data
    let width: Int32
    let height: Int32
    var recycled = false

    init(data: Data = Data()) {
        let source = CGImageSourceCreateWithData(data as CFData, nil)
        let decoded = source.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        self.data = data
        cgImage = decoded
        width = Int32(decoded?.width ?? 0)
        height = Int32(decoded?.height ?? 0)
    }

    init(width: Int32, height: Int32) {
        data = Data()
        cgImage = nil
        self.width = width
        self.height = height
    }
}

final class NativeNanoSession {
    let uri: String
    let method: String
    let headers: UInt32
    let parameters: UInt32

    init(uri: String, method: String, headers: UInt32, parameters: UInt32) {
        self.uri = uri
        self.method = method
        self.headers = headers
        self.parameters = parameters
    }
}

final class NativeNanoResponse {
    var headers: [(String, String)] = []
    var text: String

    init(text: String = "") {
        self.text = text
    }
}

final class NativeCountDown {
    var count: Int32

    init(_ count: Int32) {
        self.count = count
    }
}

final class NativeFutureTask {
    let callable: UInt32
    var result: UInt32 = 0
    var done = false

    init(_ callable: UInt32) {
        self.callable = callable
    }
}

final class NativeBitSet {
    var bits = Set<Int>()
}

final class NativeParsePosition {
    var index: Int32
    var errorIndex: Int32 = -1

    init(_ index: Int32) {
        self.index = index
    }
}

extension VirtualMachine {
    func installPlatformCoverageStandIns() {
        installSerializationCoverageStandIns()
        installCoroutinesCoverageStandIns()
        installOkHttpCoverageStandIns()
        installJsoupCoverageStandIns()
        installAndroidCoverageStandIns()
        installAnimeExtraCoverageStandIns()
        installJavaUtilityCoverageStandIns()
    }

    private func coverageBool(_ value: Bool) -> RuntimeValue {
        .int(value ? 1 : 0)
    }

    // MARK: - kotlinx.serialization

    private func installSerializationCoverageStandIns() {
        Self.librarySupertypes["kotlinx.serialization.json.internal.JsonTreeDecoder"] = [
            "kotlinx.serialization.encoding.CompositeDecoder",
            "kotlinx.serialization.encoding.Decoder",
            "kotlinx.serialization.encoding.AbstractDecoder",
        ]
        Self.librarySupertypes["kotlinx.serialization.json.internal.JsonTreeEncoder"] = [
            "kotlinx.serialization.encoding.CompositeEncoder",
            "kotlinx.serialization.encoding.Encoder",
            "kotlinx.serialization.encoding.AbstractEncoder",
        ]
        Self.librarySupertypes["kotlinx.serialization.json.Json"] = ["kotlinx.serialization.StringFormat"]
        Self.librarySupertypes["kotlinx.serialization.protobuf.ProtoBuf"] = ["kotlinx.serialization.BinaryFormat"]
        Self.librarySupertypes["kotlinx.serialization.internal.PluginGeneratedSerialDescriptor"] = [
            "kotlinx.serialization.descriptors.SerialDescriptor",
        ]

        register("kotlinx.serialization.internal.GeneratedSerializer$DefaultImpls.typeParametersSerializers(Lkotlinx/serialization/internal/GeneratedSerializer;)[Lkotlinx/serialization/KSerializer;") { vm, _ in
            .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Lkotlinx/serialization/KSerializer;", words: []))))
        }
        register("kotlinx.serialization.internal.PairSerializer.<init>(Lkotlinx/serialization/KSerializer;Lkotlinx/serialization/KSerializer;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PairSerializer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSerializerBox(first: vm.handle(args, 1), second: vm.handle(args, 2))
            return .void
        }
        register("kotlinx.serialization.internal.TripleSerializer.<init>(Lkotlinx/serialization/KSerializer;Lkotlinx/serialization/KSerializer;Lkotlinx/serialization/KSerializer;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("TripleSerializer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSerializerBox(first: vm.handle(args, 1), second: vm.handle(args, 2))
            return .void
        }
        register("kotlinx.serialization.internal.ReferenceArraySerializer.<init>(Lkotlin/reflect/KClass;Lkotlinx/serialization/KSerializer;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ReferenceArraySerializer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSerializerBox(first: vm.handle(args, 2))
            return .void
        }
        register("kotlinx.serialization.internal.ObjectSerializer.<init>(Ljava/lang/String;Ljava/lang/Object;[Ljava/lang/annotation/Annotation;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ObjectSerializer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSerializerBox(first: vm.handle(args, 2))
            return .void
        }
        register("kotlinx.serialization.SealedClassSerializer.<init>(Ljava/lang/String;Lkotlin/reflect/KClass;[Lkotlin/reflect/KClass;[Lkotlinx/serialization/KSerializer;[Ljava/lang/annotation/Annotation;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SealedClassSerializer.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSerializerBox()
            return .void
        }
        register("kotlinx.serialization.internal.EnumsKt.createSimpleEnumSerializer(Ljava/lang/String;[Ljava/lang/Enum;)Lkotlinx/serialization/KSerializer;") { vm, args in
            .object(vm.allocateForeign("kotlinx.serialization.internal.EnumSerializer", NativeSerializerBox(first: vm.handle(args, 1))))
        }
        register("kotlinx.serialization.internal.EnumsKt.createAnnotatedEnumSerializer(Ljava/lang/String;[Ljava/lang/Enum;[Ljava/lang/String;[[Ljava/lang/annotation/Annotation;[Ljava/lang/annotation/Annotation;)Lkotlinx/serialization/KSerializer;") { vm, args in
            .object(vm.allocateForeign("kotlinx.serialization.internal.EnumSerializer", NativeSerializerBox(first: vm.handle(args, 1))))
        }
        register("kotlinx.serialization.builtins.BuiltinSerializersKt.ByteArraySerializer()Lkotlinx/serialization/KSerializer;") { vm, _ in
            .object(vm.allocateForeign("kotlinx.serialization.internal.ByteArraySerializer", NativeSerializerBox()))
        }
        register("kotlinx.serialization.encoding.AbstractDecoder.decodeSerializableValue(Lkotlinx/serialization/DeserializationStrategy;Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            _ = vm.handle(args, 1)
            return .object(vm.handle(args, 2))
        }
        register("kotlinx.serialization.encoding.AbstractEncoder.encodeSerializableValue(Lkotlinx/serialization/SerializationStrategy;Ljava/lang/Object;)V") { _, _ in .void }
        register("kotlinx.serialization.modules.SerializersModuleBuildersKt.EmptySerializersModule()Lkotlinx/serialization/modules/SerializersModule;") { vm, _ in
            .object(vm.allocateForeign("kotlinx.serialization.modules.SerializersModule", NSNull()))
        }
        register("kotlinx.serialization.modules.SerializersModuleKt.plus(Lkotlinx/serialization/modules/SerializersModule;Lkotlinx/serialization/modules/SerializersModule;)Lkotlinx/serialization/modules/SerializersModule;") { vm, args in
            .object(vm.handle(args, 0) != 0 ? vm.handle(args, 0) : vm.handle(args, 1))
        }
        register("kotlinx.serialization.modules.PolymorphicModuleBuilder.<init>(Lkotlin/reflect/KClass;Lkotlinx/serialization/KSerializer;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("PolymorphicModuleBuilder.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSerializerBox(first: vm.handle(args, 2))
            return .void
        }
        register("kotlinx.serialization.protobuf.ProtoIntegerType.values()[Lkotlinx/serialization/protobuf/ProtoIntegerType;") { vm, _ in
            let names = ["DEFAULT", "SIGNED", "FIXED"]
            let words = names.map { vm.enumConstant(owner: "kotlinx.serialization.protobuf.ProtoIntegerType", names: names, wanted: $0) }
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Lkotlinx/serialization/protobuf/ProtoIntegerType;", words: words))))
        }
        register("kotlinx.serialization.json.JsonNames.names()[Ljava/lang/String;") { vm, _ in
            .object(vm.javaStringArray([]))
        }
        register("kotlinx.serialization.json.JsonBuilder.setLenient(Z)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeJsonBuilder.self)?.ignoreUnknownKeys = vm.int(args, 1) != 0
            return .void
        }
        register("kotlinx.serialization.json.JsonKt.Json(Lkotlinx/serialization/json/Json;Lkotlin/jvm/functions/Function1;)Lkotlinx/serialization/json/Json;") { vm, args in
            let builder = vm.allocateForeign("kotlinx.serialization.json.JsonBuilder", NativeJsonBuilder())
            if vm.handle(args, 1) != 0 {
                _ = try? vm.call(method: "invoke", descriptor: "(Ljava/lang/Object;)Ljava/lang/Object;", on: vm.handle(args, 1), arguments: [.object(builder)])
            }
            return .object(vm.allocateForeign("kotlinx.serialization.json.Json", NativeJsonBuilder()))
        }
        register("kotlinx.serialization.json.JsonElementBuildersKt.add(Lkotlinx/serialization/json/JsonArrayBuilder;Ljava/lang/String;)Z") { vm, args in
            let element = vm.jsonStringHandle(vm.text(args, 1))
            vm.jsonElement(at: vm.handle(args, 0))?.elements.append(element)
            return .int(1)
        }
        register("kotlinx.serialization.json.JsonElementBuildersKt.add(Lkotlinx/serialization/json/JsonArrayBuilder;Ljava/lang/Number;)Z") { vm, args in
            let element = vm.jsonNumberHandle(vm.stringValue(of: vm.handle(args, 1)))
            vm.jsonElement(at: vm.handle(args, 0))?.elements.append(element)
            return .int(1)
        }
        register("kotlinx.serialization.json.JsonElementBuildersKt.addAllStrings(Lkotlinx/serialization/json/JsonArrayBuilder;Ljava/util/Collection;)Z") { vm, args in
            guard let builder = vm.jsonElement(at: vm.handle(args, 0)) else { return .int(0) }
            for item in vm.broadItems(args, 1) { builder.elements.append(vm.jsonStringHandle(vm.stringValue(of: item))) }
            return .int(1)
        }
        register("kotlinx.serialization.json.JsonElementBuildersKt.put(Lkotlinx/serialization/json/JsonObjectBuilder;Ljava/lang/String;Ljava/lang/Void;)Lkotlinx/serialization/json/JsonElement;") { vm, args in
            let value = vm.jsonNullHandle()
            vm.jsonElement(at: vm.handle(args, 0))?.setMember(vm.text(args, 1), value)
            return .object(value)
        }
        register("kotlinx.serialization.json.JsonElementKt.JsonUnquotedLiteral(Ljava/lang/String;)Lkotlinx/serialization/json/JsonPrimitive;") { vm, args in
            .object(vm.jsonNumberHandle(vm.text(args, 0)))
        }
        register("kotlinx.serialization.json.JsonElementKt.getFloatOrNull(Lkotlinx/serialization/json/JsonPrimitive;)Ljava/lang/Float;") { vm, args in
            guard let text = vm.jsonPrimitiveText(vm.handle(args, 0)), let value = Float(text) else { return .object(0) }
            return .object(vm.boxedFloat(value))
        }
        register("kotlinx.serialization.json.JsonElementKt.getFloat(Lkotlinx/serialization/json/JsonPrimitive;)F") { vm, args in
            .float(Float(vm.jsonPrimitiveText(vm.handle(args, 0)) ?? "0") ?? 0)
        }
        register("kotlinx.serialization.json.JvmStreamsKt.decodeFromStream(Lkotlinx/serialization/json/Json;Lkotlinx/serialization/DeserializationStrategy;Ljava/io/InputStream;)Ljava/lang/Object;") { vm, args in
            let stream = vm.handle(args, 2)
            let data: Data
            if let source = vm.payload(at: stream, as: NativeSource.self) {
                data = source.remaining
            } else {
                data = Data()
            }
            let text = String(decoding: data, as: UTF8.self)
            let element = (try? vm.jsonHandle(fromText: text)) ?? vm.jsonNullHandle()
            if let outcome = try? vm.call(method: "deserialize", descriptor: "(Lkotlinx/serialization/encoding/Decoder;)Ljava/lang/Object;", on: vm.handle(args, 1), arguments: [.object(element)]) {
                return outcome.value
            }
            return .object(0)
        }
        register("kotlinx.serialization.descriptors.SerialDescriptorsKt.SerialDescriptor(Ljava/lang/String;Lkotlinx/serialization/descriptors/SerialDescriptor;)Lkotlinx/serialization/descriptors/SerialDescriptor;") { vm, args in
            let descriptor = NativeSerialDescriptor(name: vm.text(args, 0))
            if vm.handle(args, 1) != 0 {
                descriptor.elementDescriptors = [vm.handle(args, 1)]
                descriptor.kind = 2
            }
            return .object(vm.allocateForeign("kotlinx.serialization.descriptors.SerialDescriptor", descriptor))
        }
        register("kotlinx.serialization.internal.PluginExceptionsKt.throwArrayMissingFieldException([I[ILkotlinx/serialization/descriptors/SerialDescriptor;)V") { vm, _ in
            _ = vm
            throw InterpreterError.javaException("MissingFieldException: An array field is missing.")
        }
    }

    // MARK: - kotlinx.coroutines

    private func installCoroutinesCoverageStandIns() {
        let unit: (VirtualMachine) -> RuntimeValue = { vm in
            .object(vm.allocateForeign("kotlin.Unit", NSNull()))
        }
        register("kotlinx.coroutines.AwaitKt.awaitAll([Lkotlinx/coroutines/Deferred;Lkotlin/coroutines/Continuation;)Ljava/lang/Object;") { vm, args in
            var results: [UInt32] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 0)) {
                for deferred in array.words {
                    results.append(vm.payload(at: deferred, as: NativeDeferred.self)?.result ?? 0)
                }
            }
            return .object(vm.listHandle(results))
        }
        register("kotlinx.coroutines.AwaitKt.joinAll(Ljava/util/Collection;Lkotlin/coroutines/Continuation;)Ljava/lang/Object;") { vm, _ in
            unit(vm)
        }
        register("kotlinx.coroutines.CoroutineScopeKt.isActive(Lkotlinx/coroutines/CoroutineScope;)Z") { _, _ in .int(1) }
        register("kotlinx.coroutines.CoroutineScopeKt.ensureActive(Lkotlinx/coroutines/CoroutineScope;)V") { _, _ in .void }
        register("kotlinx.coroutines.CoroutineScopeKt.cancel$default(Lkotlinx/coroutines/CoroutineScope;Ljava/lang/String;Ljava/lang/Throwable;ILjava/lang/Object;)V") { _, _ in .void }
        register("kotlinx.coroutines.DelayKt.delay(JLkotlin/coroutines/Continuation;)Ljava/lang/Object;") { vm, _ in unit(vm) }
        register("kotlinx.coroutines.DelayKt.awaitCancellation(Lkotlin/coroutines/Continuation;)Ljava/lang/Object;") { vm, _ in unit(vm) }
        register("kotlinx.coroutines.sync.SemaphoreKt.Semaphore$default(IIILjava/lang/Object;)Lkotlinx/coroutines/sync/Semaphore;") { vm, args in
            .object(vm.allocateForeign("kotlinx.coroutines.sync.Semaphore", NativeBox(UInt32(bitPattern: vm.int(args, 0)))))
        }
        register("kotlinx.coroutines.SupervisorKt.SupervisorJob$default(Lkotlinx/coroutines/Job;ILjava/lang/Object;)Lkotlinx/coroutines/CompletableJob;") { vm, _ in
            .object(vm.allocateForeign("kotlinx.coroutines.Job", NativeDeferred()))
        }
        register("kotlinx.coroutines.Job$DefaultImpls.cancel$default(Lkotlinx/coroutines/Job;Ljava/util/concurrent/CancellationException;ILjava/lang/Object;)V") { _, _ in .void }
        register("kotlinx.coroutines.JobKt.ensureActive(Lkotlin/coroutines/CoroutineContext;)V") { _, _ in .void }
        register("kotlinx.coroutines.JobKt.cancelChildren$default(Lkotlin/coroutines/CoroutineContext;Ljava/util/concurrent/CancellationException;ILjava/lang/Object;)V") { _, _ in .void }
        register("kotlinx.coroutines.BuildersKt.runBlockingK(Lkotlin/coroutines/CoroutineContext;Lkotlin/jvm/functions/Function2;)Ljava/lang/Object;") { vm, args in
            let block = vm.handle(args, 1)
            let outcome = try vm.call(
                method: "invoke",
                descriptor: "(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;",
                on: block,
                arguments: [.object(vm.runtimeInstance("kotlinx.coroutines.CoroutineScope")), .object(0)]
            )
            return outcome.value
        }
        register("kotlinx.coroutines.CompletableDeferred.join(Lkotlin/coroutines/Continuation;)Ljava/lang/Object;") { vm, _ in unit(vm) }
        register("kotlinx.coroutines.channels.ChannelKt.Channel$default(ILkotlinx/coroutines/channels/BufferOverflow;Lkotlin/jvm/functions/Function1;ILjava/lang/Object;)Lkotlinx/coroutines/channels/Channel;") { vm, _ in
            .object(vm.allocateForeign("kotlinx.coroutines.channels.Channel", NativeList()))
        }
        register("kotlinx.coroutines.channels.ChannelResult.getOrNull-impl(Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            .object(vm.handle(args, 0))
        }
    }

    // MARK: - OkHttp and Okio

    private func installOkHttpCoverageStandIns() {
        let requestBody = "okhttp3.RequestBody"
        register("okhttp3.RequestBody$Companion.create$default(Lokhttp3/RequestBody$Companion;Lokio/ByteString;Lokhttp3/MediaType;ILjava/lang/Object;)Lokhttp3/RequestBody;") { vm, args in
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.data ?? Data()
            let type = vm.payload(at: vm.handle(args, 2), as: String.self)
            return .object(vm.allocateForeign(requestBody, NativeRequestBody(data, contentType: type)))
        }
        register("okhttp3.RequestBody$Companion.create(Lokio/ByteString;Lokhttp3/MediaType;)Lokhttp3/RequestBody;") { vm, args in
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.data ?? Data()
            let type = vm.payload(at: vm.handle(args, 2), as: String.self)
            return .object(vm.allocateForeign(requestBody, NativeRequestBody(data, contentType: type)))
        }
        register("okhttp3.ResponseBody$Companion.create$default(Lokhttp3/ResponseBody$Companion;Lokio/BufferedSource;Lokhttp3/MediaType;JILjava/lang/Object;)Lokhttp3/ResponseBody;") { vm, args in
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.remaining ?? Data()
            return .object(vm.allocateForeign("okhttp3.ResponseBody", data))
        }
        register("okhttp3.ResponseBody$Companion.create$default(Lokhttp3/ResponseBody$Companion;Ljava/lang/String;Lokhttp3/MediaType;ILjava/lang/Object;)Lokhttp3/ResponseBody;") { vm, args in
            .object(vm.allocateForeign("okhttp3.ResponseBody", Data(vm.text(args, 1).utf8)))
        }
        register("okhttp3.ResponseBody$Companion.create$default(Lokhttp3/ResponseBody$Companion;[BLokhttp3/MediaType;ILjava/lang/Object;)Lokhttp3/ResponseBody;") { vm, args in
            .object(vm.allocateForeign("okhttp3.ResponseBody", vm.byteArrayData(vm.handle(args, 1))))
        }
        register("okhttp3.MediaType$Companion.parse(Ljava/lang/String;)Lokhttp3/MediaType;") { vm, args in
            .object(vm.allocateForeign("okhttp3.MediaType", vm.text(args, 1)))
        }
        register("okhttp3.MediaType.charset$default(Lokhttp3/MediaType;Ljava/nio/charset/Charset;ILjava/lang/Object;)Ljava/nio/charset/Charset;") { vm, args in
            let charset = vm.handle(args, 1) != 0 && (vm.int(args, 2) & 2) == 0
                ? vm.broadCharsetName(vm.handle(args, 1))
                : "UTF-8"
            return .object(vm.allocateForeign("java.nio.charset.Charset", NativeCharset(charset)))
        }
        register("okhttp3.ResponseBody.contentLength()J") { vm, args in
            .long(Int64((vm.payload(at: vm.handle(args, 0), as: Data.self) ?? Data()).count))
        }
        register("okhttp3.Headers$Companion.of([Ljava/lang/String;)Lokhttp3/Headers;") { vm, args in
            let headers = NativeHeaders()
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                let values = array.words.map { vm.stringValue(of: $0) }
                var index = 0
                while index + 1 < values.count {
                    headers.entries.append((values[index], values[index + 1]))
                    index += 2
                }
            }
            return .object(vm.allocateForeign("okhttp3.Headers", headers))
        }
        register("okhttp3.ConnectionPool.<init>(IJLjava/util/concurrent/TimeUnit;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ConnectionPool.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("okhttp3.MultipartBody$Builder.<init>(Ljava/lang/String;ILkotlin/jvm/internal/DefaultConstructorMarker;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("MultipartBody.Builder.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeRequestBody(Data())
            return .void
        }
        register("okhttp3.internal._UtilCommonKt.getCommonEmptyHeaders()Lokhttp3/Headers;") { vm, _ in
            .object(vm.allocateForeign("okhttp3.Headers", NativeHeaders()))
        }
        register("okhttp3.internal._UtilCommonKt.closeQuietly(Ljava/io/Closeable;)V") { vm, args in
            let closeable = vm.handle(args, 0)
            if closeable != 0 { _ = try? vm.call(method: "close", descriptor: "()V", on: closeable) }
            return .void
        }
        register("okhttp3.Request$Builder.delete$default(Lokhttp3/Request$Builder;Lokhttp3/RequestBody;ILjava/lang/Object;)Lokhttp3/Request$Builder;") { vm, args in
            let request = try vm.request(args, 0, "Request.Builder.delete")
            request.method = "DELETE"
            request.body = vm.payload(at: vm.handle(args, 1), as: NativeRequestBody.self)?.data
            request.contentType = vm.payload(at: vm.handle(args, 1), as: NativeRequestBody.self)?.contentType
            return .object(vm.handle(args, 0))
        }

        let httpUrl = "okhttp3.HttpUrl"
        register("\(httpUrl).encodedPathSegments()Ljava/util/List;") { vm, args in
            let url = try vm.url(args, 0, "HttpUrl.encodedPathSegments")
            return .object(vm.listHandle(url.segments.map { vm.stringHandle($0) }))
        }
        register("\(httpUrl).pathSize()I") { vm, args in
            let url = try vm.url(args, 0, "HttpUrl.pathSize")
            return .int(Int32(url.segments.count))
        }
        let builder = "okhttp3.HttpUrl$Builder"
        register("\(builder).addEncodedPathSegment(Ljava/lang/String;)Lokhttp3/HttpUrl$Builder;") { vm, args in
            let url = try vm.url(args, 0, "HttpUrl.Builder.addEncodedPathSegment")
            url.segments.append(vm.text(args, 1))
            return .object(vm.handle(args, 0))
        }
        register("\(builder).encodedFragment(Ljava/lang/String;)Lokhttp3/HttpUrl$Builder;") { vm, args in
            let url = try vm.url(args, 0, "HttpUrl.Builder.encodedFragment")
            url.fragment = vm.handle(args, 1) == 0 ? nil : vm.text(args, 1)
            return .object(vm.handle(args, 0))
        }

        register("okio.Buffer.readByteArray(J)[B") { vm, args in
            guard let source = vm.payload(at: vm.handle(args, 0), as: NativeSource.self) else { return .object(vm.byteArray(Data())) }
            let count = max(Int(vm.long(args, 1)), 0)
            let data = Data(source.remaining.prefix(count))
            source.offset += data.count
            return .object(vm.byteArray(data))
        }
        register("okio.Buffer.outputStream()Ljava/io/OutputStream;") { vm, args in
            guard let source = vm.payload(at: vm.handle(args, 0), as: NativeSource.self) else {
                return .object(vm.allocateForeign("java.io.OutputStream", NativeSource(Data())))
            }
            return .object(vm.allocateForeign("java.io.OutputStream", source))
        }
        register("okio.Buffer.readAndWriteUnsafe$default(Lokio/Buffer;Lokio/Buffer$UnsafeCursor;ILjava/lang/Object;)Lokio/Buffer$UnsafeCursor;") { vm, args in
            if vm.handle(args, 1) != 0 { return .object(vm.handle(args, 1)) }
            return .object(vm.allocateForeign("okio.Buffer$UnsafeCursor", NSNull()))
        }
        register("okio.ByteString$Companion.decodeBase64(Ljava/lang/String;)Lokio/ByteString;") { vm, args in
            let data = Data(base64Encoded: vm.text(args, 1), options: .ignoreUnknownCharacters) ?? Data()
            return .object(vm.allocateForeign("okio.ByteString", NativeSource(data)))
        }
        register("okio.ByteString$Companion.of$default(Lokio/ByteString$Companion;[BIIILjava/lang/Object;)Lokio/ByteString;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else {
                return .object(vm.allocateForeign("okio.ByteString", NativeSource(Data())))
            }
            let mask = Int(vm.int(args, 4))
            let offset = (mask & 2) != 0 ? 0 : Int(vm.int(args, 2))
            let count = (mask & 4) != 0 ? array.words.count - offset : Int(vm.int(args, 3))
            let start = min(max(offset, 0), array.words.count)
            let end = min(start + max(count, 0), array.words.count)
            let data = Data(array.words[start..<end].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.allocateForeign("okio.ByteString", NativeSource(data)))
        }
        register("okio.Utf8.size$default(Ljava/lang/String;IIILjava/lang/Object;)J") { vm, args in
            let text = vm.text(args, 0)
            let units = Array(text.utf16)
            let mask = Int(vm.int(args, 3))
            let beginIndex = (mask & 2) != 0 ? 0 : Int(vm.int(args, 1))
            let endIndex = (mask & 4) != 0 ? units.count : Int(vm.int(args, 2))
            let start = min(max(beginIndex, 0), units.count)
            let end = min(max(endIndex, start), units.count)
            let slice = String(decoding: units[start..<end], as: UTF16.self)
            return .long(Int64(slice.utf8.count))
        }
        let forwarding = "okio.ForwardingSource"
        register("\(forwarding).<init>(Lokio/Source;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ForwardingSource.<init>") }
            let data = vm.payload(at: vm.handle(args, 1), as: NativeSource.self)?.remaining ?? Data()
            vm.foreign[vm.handle(args, 0)] = NativeSource(data)
            return .void
        }
        register("\(forwarding).read(Lokio/Buffer;J)J") { vm, args in
            guard let source = vm.payload(at: vm.handle(args, 0), as: NativeSource.self),
                  let buffer = vm.payload(at: vm.handle(args, 1), as: NativeSource.self) else { return .long(-1) }
            let wanted = max(Int(vm.long(args, 2)), 0)
            guard source.offset < source.data.count else { return .long(-1) }
            let taken = min(wanted, source.data.count - source.offset)
            let chunk = source.data[source.offset..<(source.offset + taken)]
            source.offset += taken
            buffer.data.append(chunk)
            return .long(Int64(taken))
        }
        register("\(forwarding).close()V") { _, _ in .void }
        register("okio.Okio.cipherSource(Lokio/Source;Ljavax/crypto/Cipher;)Lokio/CipherSource;") { vm, args in
            let input = vm.payload(at: vm.handle(args, 0), as: NativeSource.self)?.remaining ?? Data()
            if let cipher = vm.payload(at: vm.handle(args, 1), as: NativeCipher.self) {
                return .object(vm.allocateForeign("okio.CipherSource", NativeSource(vm.coverageCipherRun(cipher, input))))
            }
            return .object(vm.allocateForeign("okio.CipherSource", NativeSource(input)))
        }
    }

    // MARK: - jsoup

    private func installJsoupCoverageStandIns() {
        let element = "org.jsoup.nodes.Element"
        register("\(element).normalName()Ljava/lang/String;") { vm, args in
            let node = try vm.node(args, 0, "Element.normalName")
            return .object(vm.stringHandle(node.tag.lowercased()))
        }
        register("\(element).isBlock()Z") { vm, args in
            let node = try vm.node(args, 0, "Element.isBlock")
            let blockTags: Set<String> = [
                "html", "body", "div", "p", "h1", "h2", "h3", "h4", "h5", "h6", "ul", "ol", "li",
                "table", "tr", "td", "th", "section", "article", "header", "footer", "nav", "aside",
                "blockquote", "pre", "figure", "figcaption", "main", "form", "fieldset", "hr", "dl", "dt", "dd",
            ]
            return .int(blockTags.contains(node.tag.lowercased()) ? 1 : 0)
        }
        register("\(element).<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Element.<init>") }
            vm.foreign[vm.handle(args, 0)] = HtmlNode(tag: vm.text(args, 1))
            return .void
        }
        register("org.jsoup.Jsoup.parse(Ljava/io/InputStream;Ljava/lang/String;Ljava/lang/String;Lorg/jsoup/parser/Parser;)Lorg/jsoup/nodes/Document;") { vm, args in
            let source = vm.stream(args, 0, "Jsoup.parse")
            let text = String(decoding: source.remaining, as: UTF8.self)
            let base = vm.string(at: vm.handle(args, 2)) ?? ""
            return .object(vm.documentHandle(HtmlParser.parse(text), baseUri: base))
        }
        register("org.jsoup.Jsoup.parse(Ljava/lang/String;Ljava/lang/String;Lorg/jsoup/parser/Parser;)Lorg/jsoup/nodes/Document;") { vm, args in
            let base = vm.string(at: vm.handle(args, 1)) ?? ""
            return .object(vm.documentHandle(HtmlParser.parse(vm.text(args, 0)), baseUri: base))
        }
        register("org.jsoup.parser.Parser.xmlParser()Lorg/jsoup/parser/Parser;") { vm, _ in
            .object(vm.allocateForeign("org.jsoup.parser.Parser", "xml"))
        }
        register("org.jsoup.parser.Parser.htmlParser()Lorg/jsoup/parser/Parser;") { vm, _ in
            .object(vm.allocateForeign("org.jsoup.parser.Parser", "html"))
        }
        register("org.jsoup.select.Evaluator$Id.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Evaluator.Id.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeEvaluator(tag: "#" + vm.text(args, 1))
            return .void
        }
        register("org.jsoup.select.Evaluator$Class.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Evaluator.Class.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeEvaluator(tag: "." + vm.text(args, 1))
            return .void
        }
        register("org.jsoup.select.Collector.findFirst(Lorg/jsoup/select/Evaluator;Lorg/jsoup/nodes/Element;)Lorg/jsoup/nodes/Element;") { vm, args in
            guard let evaluator = vm.payload(at: vm.handle(args, 0), as: NativeEvaluator.self) else { return .object(0) }
            let root = try vm.node(args, 1, "Collector.findFirst")
            guard let found = CssSelector.first(root, evaluator.tag) else { return .object(0) }
            return .object(vm.allocateForeign("org.jsoup.nodes.Element", found))
        }
        register("org.jsoup.select.Elements.<init>(Ljava/util/List;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Elements.<init>") }
            let items = vm.elements(of: vm.handle(args, 1)) ?? []
            vm.foreign[vm.handle(args, 0)] = NativeList(items)
            return .void
        }
        register("org.jsoup.select.QueryParser.parse(Ljava/lang/String;)Lorg/jsoup/select/Evaluator;") { vm, args in
            .object(vm.allocateForeign("org.jsoup.select.Evaluator", NativeEvaluator(tag: vm.text(args, 0))))
        }
        register("org.jsoup.helper.Validate.notNull(Ljava/lang/Object;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else {
                throw InterpreterError.javaException("IllegalArgumentException: Object must not be null")
            }
            return .void
        }
    }

    // MARK: - Android views, graphics and shared preferences

    private func installAndroidCoverageStandIns() {
        let activity = "android.app.Activity"
        register("\(activity).onCreate(Landroid/os/Bundle;)V") { _, _ in .void }
        register("\(activity).finish()V") { _, _ in .void }
        register("\(activity).getIntent()Landroid/content/Intent;") { vm, _ in
            .object(vm.runtimeInstance("android.content.Intent"))
        }
        for owner in ["android.content.Context", "android.app.Activity", "android.app.Application"] {
            register("\(owner).getFilesDir()Ljava/io/File;") { vm, _ in
                .object(vm.allocateForeign("java.io.File", NativeFile(NSTemporaryDirectory())))
            }
            register("\(owner).getCacheDir()Ljava/io/File;") { vm, _ in
                .object(vm.allocateForeign("java.io.File", NativeFile(NSTemporaryDirectory())))
            }
            register("\(owner).getPackageName()Ljava/lang/String;") { vm, _ in
                .object(vm.stringHandle("tachidoku"))
            }
            register("\(owner).getApplicationContext()Landroid/content/Context;") { vm, args in
                .object(vm.handle(args, 0))
            }
        }

        // SharedPreferences floats and the full map.
        let prefs = "android.content.SharedPreferences"
        register("\(prefs).getFloat(Ljava/lang/String;F)F") { vm, args in
            let preferences = vm.payload(at: vm.handle(args, 0), as: NativePreferences.self)
            return .float(preferences?.floats[vm.text(args, 1)] ?? vm.float(args, 2))
        }
        register("\(prefs).getAll()Ljava/util/Map;") { vm, args in
            let map = NativeMap()
            let preferences = vm.payload(at: vm.handle(args, 0), as: NativePreferences.self)
            for (key, value) in preferences?.booleans ?? [:] { map.entries[key] = vm.boxedBoolean(value) }
            for (key, value) in preferences?.strings ?? [:] { map.entries[key] = vm.stringHandle(value) }
            for (key, value) in preferences?.integers ?? [:] { map.entries[key] = vm.boxedInt(value) }
            for (key, value) in preferences?.longs ?? [:] { map.entries[key] = vm.boxedLong(value) }
            for (key, value) in preferences?.floats ?? [:] { map.entries[key] = vm.boxedFloat(value) }
            for (key, value) in preferences?.stringSets ?? [:] {
                map.entries[key] = vm.listHandle(value.map { vm.stringHandle($0) }, className: "java.util.LinkedHashSet")
            }
            return .object(vm.allocateForeign("java.util.HashMap", map))
        }
        register("android.content.SharedPreferences$Editor.putFloat(Ljava/lang/String;F)Landroid/content/SharedPreferences$Editor;") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativePreferences.self)?.floats[vm.text(args, 1)] = vm.float(args, 2)
            return .object(vm.handle(args, 0))
        }

        // Bitmaps, canvas and paint.
        let bitmap = "android.graphics.Bitmap"
        register("android.graphics.BitmapFactory.decodeStream(Ljava/io/InputStream;)Landroid/graphics/Bitmap;") { vm, args in
            let source = vm.stream(args, 0, "BitmapFactory.decodeStream")
            let data = source.remaining
            source.offset = source.data.count
            return .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(data: data)))
        }
        register("android.graphics.BitmapFactory.decodeStream(Ljava/io/InputStream;Landroid/graphics/Rect;Landroid/graphics/BitmapFactory$Options;)Landroid/graphics/Bitmap;") { vm, args in
            let source = vm.stream(args, 0, "BitmapFactory.decodeStream")
            let data = source.remaining
            source.offset = source.data.count
            return .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(data: data)))
        }
        register("android.graphics.BitmapFactory.decodeByteArray([BII)Landroid/graphics/Bitmap;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(0) }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(data: data)))
        }
        register("android.graphics.BitmapFactory.decodeByteArray([BIILandroid/graphics/BitmapFactory$Options;)Landroid/graphics/Bitmap;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(0) }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(data: data)))
        }
        register("\(bitmap).getWidth()I") { vm, args in .int(vm.payload(at: vm.handle(args, 0), as: NativeCoverageBitmap.self)?.width ?? 0) }
        register("\(bitmap).getHeight()I") { vm, args in .int(vm.payload(at: vm.handle(args, 0), as: NativeCoverageBitmap.self)?.height ?? 0) }
        register("\(bitmap).recycle()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeCoverageBitmap.self)?.recycled = true
            return .void
        }
        register("\(bitmap).isRecycled()Z") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeCoverageBitmap.self)?.recycled == true ? 1 : 0)
        }
        for descriptor in ["(IILandroid/graphics/Bitmap$Config;)Landroid/graphics/Bitmap;", "(IILandroid/graphics/Bitmap$Config;I)Landroid/graphics/Bitmap;"] {
            register("\(bitmap).createBitmap\(descriptor)") { vm, args in
                .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(width: vm.int(args, 0), height: vm.int(args, 1))))
            }
        }
        register("\(bitmap).createBitmap([IIILandroid/graphics/Bitmap$Config;)Landroid/graphics/Bitmap;") { vm, args in
            .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(width: vm.int(args, 1), height: vm.int(args, 2))))
        }
        register("\(bitmap).createBitmap(Landroid/graphics/Bitmap;IIII)Landroid/graphics/Bitmap;") { vm, args in
            .object(vm.allocateForeign(bitmap, NativeCoverageBitmap(width: vm.int(args, 3), height: vm.int(args, 4))))
        }
        register("\(bitmap).compress(Landroid/graphics/Bitmap$CompressFormat;ILjava/io/OutputStream;)Z") { vm, args in
            guard let bitmap = vm.payload(at: vm.handle(args, 0), as: NativeCoverageBitmap.self),
                  let image = bitmap.cgImage else { return .int(0) }
            let format = vm.payload(at: vm.handle(args, 1), as: NativeEnum.self)?.name ?? "JPEG"
            let quality = max(min(CGFloat(vm.int(args, 2)) / 100, 1), 0)
            let output = NSMutableData()
            let type = format.uppercased().contains("PNG") ? "public.png" : "public.jpeg"
            guard let destination = CGImageDestinationCreateWithData(output, type as CFString, 1, nil) else {
                return .int(0)
            }
            let properties = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
            CGImageDestinationAddImage(destination, image, properties)
            guard CGImageDestinationFinalize(destination) else { return .int(0) }
            vm.coverageOutputWrite(vm.handle(args, 3), output as Data)
            return .int(1)
        }
        let canvas = "android.graphics.Canvas"
        register("\(canvas).<init>(Landroid/graphics/Bitmap;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Canvas.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("\(canvas).drawBitmap(Landroid/graphics/Bitmap;Landroid/graphics/Rect;Landroid/graphics/Rect;Landroid/graphics/Paint;)V") { _, _ in .void }
        register("\(canvas).drawColor(I)V") { _, _ in .void }
        register("\(canvas).drawRect(Landroid/graphics/RectF;Landroid/graphics/Paint;)V") { _, _ in .void }
        for owner in ["android.graphics.Paint", "android.text.TextPaint"] {
            for descriptor in ["()V", "(I)V", "(Landroid/graphics/Paint;)V"] {
                register("\(owner).<init>\(descriptor)") { vm, args in
                    guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                    vm.foreign[vm.handle(args, 0)] = NSNull()
                    return .void
                }
            }
            for method in ["setColor(I)V", "setAntiAlias(Z)V", "setTextSize(F)V", "setFakeBoldText(Z)V", "setStyle(Landroid/graphics/Paint$Style;)V"] {
                register("\(owner).\(method)") { _, _ in .void }
            }
        }
        let color = "android.graphics.Color"
        register("\(color).parseColor(Ljava/lang/String;)I") { vm, args in
            var text = vm.text(args, 0).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let named: [String: UInt32] = [
                "black": 0xFF000000, "white": 0xFFFFFFFF, "red": 0xFFFF0000, "green": 0xFF00FF00,
                "blue": 0xFF0000FF, "gray": 0xFF888888, "grey": 0xFF888888, "transparent": 0,
            ]
            if let value = named[text] { return .int(Int32(bitPattern: value)) }
            if text.hasPrefix("#") { text.removeFirst() }
            let value = UInt32(text, radix: 16) ?? 0
            if text.count == 6 { return .int(Int32(bitPattern: 0xFF000000 | value)) }
            return .int(Int32(bitPattern: value))
        }
        register("\(color).rgb(III)I") { vm, args in
            let r = UInt32(vm.int(args, 0) & 0xFF)
            let g = UInt32(vm.int(args, 1) & 0xFF)
            let b = UInt32(vm.int(args, 2) & 0xFF)
            return .int(Int32(bitPattern: 0xFF000000 | (r << 16) | (g << 8) | b))
        }
        for (owner, descriptor) in [
            ("android.graphics.Rect", "(IIII)V"),
            ("android.graphics.RectF", "(FFFF)V"),
            ("android.graphics.drawable.ColorDrawable", "(I)V"),
            ("android.app.Dialog", "(Landroid/content/Context;I)V"),
            ("android.app.Dialog", "(Landroid/content/Context;)V"),
            ("android.widget.TextView", "(Landroid/content/Context;)V"),
            ("android.widget.EditText", "(Landroid/content/Context;)V"),
            ("android.widget.ImageView", "(Landroid/content/Context;)V"),
            ("android.text.SpannableString", "(Ljava/lang/CharSequence;)V"),
            ("android.text.SpannedString", "(Ljava/lang/CharSequence;)V"),
            ("android.text.style.ForegroundColorSpan", "(I)V"),
            ("android.text.style.StyleSpan", "(I)V"),
            ("android.text.StaticLayout", "(Ljava/lang/CharSequence;Landroid/text/TextPaint;ILandroid/text/Layout$Alignment;FFZ)V"),
            ("android.text.StaticLayout$Builder", "(Ljava/lang/CharSequence;IILandroid/text/TextPaint;I)V"),
        ] {
            register("\(owner).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                if owner.contains("SpannableString") || owner.contains("SpannedString") {
                    let text = vm.broadSequenceText(vm.handle(args, 1))
                    vm.foreign[vm.handle(args, 0)] = NativeStringBuilder(text)
                } else {
                    vm.foreign[vm.handle(args, 0)] = NSNull()
                }
                return .void
            }
        }
        register("android.text.StaticLayout$Builder.obtain(Ljava/lang/CharSequence;IILandroid/text/TextPaint;I)Landroid/text/StaticLayout$Builder;") { vm, _ in
            .object(vm.allocateForeign("android.text.StaticLayout$Builder", NSNull()))
        }
        register("android.widget.TextView.addTextChangedListener(Landroid/text/TextWatcher;)V") { _, _ in .void }
        register("android.widget.TextView.setHint(Ljava/lang/CharSequence;)V") { _, _ in .void }
        register("android.widget.TextView.setHorizontallyScrolling(Z)V") { _, _ in .void }
        register("android.widget.EditText.selectAll()V") { _, _ in .void }
        register("android.view.View.setEnabled(Z)V") { _, _ in .void }
        register("android.view.View.getRootView()Landroid/view/View;") { vm, args in .object(vm.handle(args, 0)) }
        register("android.util.Log.println(ILjava/lang/String;Ljava/lang/String;)I") { _, _ in .int(0) }
        register("android.text.Html.escapeHtml(Ljava/lang/CharSequence;)Ljava/lang/String;") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 0))
            let escaped = text
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\"", with: "&quot;")
                .replacingOccurrences(of: "'", with: "&#39;")
            return .object(vm.stringHandle(escaped))
        }
        register("android.text.util.Linkify.addLinks(Landroid/text/Spannable;I)Z") { _, _ in .int(0) }
        register("android.text.method.PasswordTransformationMethod.getInstance()Landroid/text/method/PasswordTransformationMethod;") { vm, _ in
            .object(vm.runtimeInstance("android.text.method.PasswordTransformationMethod"))
        }
        register("android.text.method.LinkMovementMethod.getInstance()Landroid/text/method/MovementMethod;") { vm, _ in
            .object(vm.runtimeInstance("android.text.method.LinkMovementMethod"))
        }
        register("android.net.Uri.fromFile(Ljava/io/File;)Landroid/net/Uri;") { vm, args in
            let path = vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""
            return .object(vm.allocateForeign("android.net.Uri", NativeAndroidUri("file://" + path)))
        }
        register("android.webkit.URLUtil.isValidUrl(Ljava/lang/String;)Z") { vm, args in
            let text = vm.text(args, 0)
            let valid = URL(string: text)?.scheme != nil
            return .int(valid ? 1 : 0)
        }
        register("android.webkit.WebView.getWebViewClassLoader()Ljava/lang/ClassLoader;") { vm, _ in
            .object(vm.allocateForeign("java.lang.ClassLoader", NSNull()))
        }
        register("android.webkit.WebView.getCurrentWebViewPackage()Landroid/content/pm/PackageInfo;") { vm, _ in
            .object(vm.allocateForeign("android.content.pm.PackageInfo", "com.android.webview"))
        }
        register("android.webkit.WebSettings.getDefaultUserAgent(Landroid/content/Context;)Ljava/lang/String;") { vm, _ in
            .object(vm.stringHandle(vm.webUserAgent ?? "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/120.0 Mobile Safari/537.36"))
        }
        let client = "android.webkit.WebViewClient"
        register("\(client).shouldInterceptRequest(Landroid/webkit/WebView;Landroid/webkit/WebResourceRequest;)Landroid/webkit/WebResourceResponse;") { vm, args in
            if let view = vm.payload(at: vm.handle(args, 0), as: NativeWebView.self), view.client != 0 {
                // Extensions override these on their own client subclasses; the base does nothing.
            }
            return .object(0)
        }
        for descriptor in [
            "onPageFinished(Landroid/webkit/WebView;Ljava/lang/String;)V",
            "onPageStarted(Landroid/webkit/WebView;Ljava/lang/String;Landroid/graphics/Bitmap;)V",
            "onLoadResource(Landroid/webkit/WebView;Ljava/lang/String;)V",
            "onReceivedError(Landroid/webkit/WebView;Landroid/webkit/WebResourceRequest;Landroid/webkit/WebResourceError;)V",
        ] {
            register("\(client).\(descriptor)") { _, _ in .void }
        }
        register("android.webkit.WebResourceResponse.<init>(Ljava/lang/String;Ljava/lang/String;ILjava/lang/String;Ljava/util/Map;Ljava/io/InputStream;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("WebResourceResponse.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        let console = "android.webkit.ConsoleMessage"
        register("\(console).lineNumber()I") { _, _ in .int(0) }
        register("\(console).message()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("")) }
        register("\(console).sourceId()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("")) }
        register("\(console).messageLevel()Landroid/webkit/ConsoleMessage$MessageLevel;") { vm, _ in
            .object(vm.enumConstant(owner: "android.webkit.ConsoleMessage$MessageLevel", names: ["TIP", "LOG", "WARNING", "ERROR", "DEBUG"], wanted: "LOG"))
        }
        register("android.webkit.ConsoleMessage$MessageLevel.values()[Landroid/webkit/ConsoleMessage$MessageLevel;") { vm, _ in
            let names = ["TIP", "LOG", "WARNING", "ERROR", "DEBUG"]
            let words = names.map { vm.enumConstant(owner: "android.webkit.ConsoleMessage$MessageLevel", names: names, wanted: $0) }
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Landroid/webkit/ConsoleMessage$MessageLevel;", words: words))))
        }
        register("android.webkit.RenderProcessGoneDetail.didCrash()Z") { _, _ in .int(0) }
        for owner in ["android.app.AlertDialog$Builder", "android.os.HandlerThread", "android.preference.PreferenceManager"] {
            register("\(owner).<init>(Landroid/content/Context;)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NSNull()
                return .void
            }
        }
        register("android.preference.PreferenceManager.getDefaultSharedPreferences(Landroid/content/Context;)Landroid/content/SharedPreferences;") { vm, _ in
            .object(vm.sharedPreferences(named: "default_preferences"))
        }
        register("android.os.HandlerThread.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("HandlerThread.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCoverageThread(runnable: 0, name: vm.text(args, 1))
            return .void
        }
        register("android.os.Process.getStartElapsedRealtime()J") { _, _ in .long(Int64(Date().timeIntervalSince1970 * 1000)) }
    }

    // MARK: - Anime extensions and NanoHTTPD

    private func installAnimeExtraCoverageStandIns() {
        let nano = "fi.iki.elonen.NanoHTTPD"
        for descriptor in ["(I)V", "(Ljava/lang/String;I)V"] {
            register("\(nano).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("NanoHTTPD.<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeCoverageSocket(port: 8080)
                return .void
            }
        }
        for method in ["start()V", "start(I)V", "start(J)V", "stop()V", "closeAllConnections()V"] {
            register("\(nano).\(method)") { _, _ in .void }
        }
        register("\(nano).isAlive()Z") { _, _ in .int(1) }
        register("\(nano).getListeningPort()I") { _, _ in .int(8080) }
        register("\(nano).wasStarted()Z") { _, _ in .int(1) }
        register("\(nano).newFixedLengthResponse(Lfi/iki/elonen/NanoHTTPD$Response$IStatus;Ljava/lang/String;Ljava/lang/String;)Lfi/iki/elonen/NanoHTTPD$Response;") { vm, args in
            .object(vm.allocateForeign("fi.iki.elonen.NanoHTTPD$Response", NativeNanoResponse(text: vm.text(args, 2))))
        }
        register("\(nano).newFixedLengthResponse(Lfi/iki/elonen/NanoHTTPD$Response$IStatus;Ljava/lang/String;Ljava/io/InputStream;J)Lfi/iki/elonen/NanoHTTPD$Response;") { vm, args in
            let source = vm.stream(args, 3, "NanoHTTPD.newFixedLengthResponse")
            let text = String(decoding: source.remaining, as: UTF8.self)
            return .object(vm.allocateForeign("fi.iki.elonen.NanoHTTPD$Response", NativeNanoResponse(text: text)))
        }
        register("\(nano).newChunkedResponse(Lfi/iki/elonen/NanoHTTPD$Response$IStatus;Ljava/lang/String;Ljava/io/InputStream;)Lfi/iki/elonen/NanoHTTPD$Response;") { vm, args in
            let source = vm.stream(args, 2, "NanoHTTPD.newChunkedResponse")
            let text = String(decoding: source.remaining, as: UTF8.self)
            return .object(vm.allocateForeign("fi.iki.elonen.NanoHTTPD$Response", NativeNanoResponse(text: text)))
        }
        let response = "fi.iki.elonen.NanoHTTPD$Response"
        register("\(response).addHeader(Ljava/lang/String;Ljava/lang/String;)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeNanoResponse.self)?.headers.append((vm.text(args, 1), vm.text(args, 2)))
            return .void
        }
        register("\(response).setGzipEncoding(Z)V") { _, _ in .void }
        register("\(response).setChunkedTransfer(Z)V") { _, _ in .void }
        register("\(response).setMimeType(Ljava/lang/String;)V") { _, _ in .void }
        register("\(response).setStatus(Lfi/iki/elonen/NanoHTTPD$Response$IStatus;)V") { _, _ in .void }
        let session = "fi.iki.elonen.NanoHTTPD$IHTTPSession"
        register("\(session).getHeaders()Ljava/util/Map;") { vm, _ in
            .object(vm.allocateForeign("java.util.HashMap", NativeMap()))
        }
        register("\(session).getParameters()Ljava/util/Map;") { vm, _ in
            .object(vm.allocateForeign("java.util.HashMap", NativeMap()))
        }
        register("\(session).getMethod()Lfi/iki/elonen/NanoHTTPD$Method;") { vm, _ in
            .object(vm.enumConstant(owner: "fi.iki.elonen.NanoHTTPD$Method", names: ["GET", "PUT", "POST", "DELETE", "HEAD", "OPTIONS", "PATCH"], wanted: "GET"))
        }
        register("\(session).getQueryParameterString()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("")) }
        register("\(session).getUri()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("/")) }

        let sourceClass = "eu.kanade.tachiyomi.animesource.online.AnimeHttpSource"
        let httpSource = "eu.kanade.tachiyomi.source.online.HttpSource"
        for owner in [sourceClass, httpSource] {
            register("\(owner).getBaseUrl()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("")) }
            register("\(owner).getName()Ljava/lang/String;") { vm, args in
                let name: String
                if let object = vm.object(at: vm.handle(args, 0)) {
                    name = vm.runtimeClassName(of: object)
                } else {
                    name = ""
                }
                return .object(vm.stringHandle(name.split(separator: ".").last.map(String.init) ?? ""))
            }
            register("\(owner).getLang()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("en")) }
        }
        register("eu.kanade.tachiyomi.animesource.ConfigurableAnimeSource$DefaultImpls.getSourcePreferences(Leu/kanade/tachiyomi/animesource/ConfigurableAnimeSource;)Landroid/content/SharedPreferences;") { vm, args in
            .object(vm.sharedPreferences(named: vm.sourcePreferenceKey(vm.handle(args, 0))))
        }
        for (owner, descriptor) in [
            ("eu.kanade.tachiyomi.animesource.model.ThumbnailInfo", "(Ljava/util/List;Ljava/util/List;)V"),
            ("eu.kanade.tachiyomi.animesource.model.TileInfo", "(IJIIII)V"),
        ] {
            register("\(owner).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NSNull()
                return .void
            }
        }
        register("eu.kanade.tachiyomi.network.interceptor.RateLimitInterceptorKt.rateLimit-SxA4cEA(Lokhttp3/OkHttpClient$Builder;IJ)Lokhttp3/OkHttpClient$Builder;") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("eu.kanade.tachiyomi.network.interceptor.SpecificHostRateLimitInterceptorKt.rateLimitHost-Wn2Vu4Y(Lokhttp3/OkHttpClient$Builder;Lokhttp3/HttpUrl;IJ)Lokhttp3/OkHttpClient$Builder;") { vm, args in
            .object(vm.handle(args, 0))
        }
    }

    // MARK: - Remaining java.util, java.text, java.security and boxed constructors

    private func installJavaUtilityCoverageStandIns() {
        // Exception constructors the published extensions mention.
        for owner in [
            "java.util.NoSuchElementException", "java.net.SocketException", "java.util.zip.ZipException",
            "java.io.EOFException", "java.io.InvalidObjectException", "java.io.NotSerializableException",
            "java.io.ObjectStreamException", "java.lang.StringIndexOutOfBoundsException", "java.lang.AssertionError",
            "java.lang.OutOfMemoryError", "java.lang.SecurityException", "java.lang.ClassNotFoundException",
            "java.security.GeneralSecurityException", "java.security.InvalidParameterException",
            "java.security.DigestException", "javax.crypto.ShortBufferException",
            "java.util.concurrent.CancellationException", "java.nio.charset.UnsupportedCharsetException",
        ] {
            register("\(owner).<init>()V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NativeThrowable(nil)
                return .void
            }
            for descriptor in ["(Ljava/lang/String;)V", "(Ljava/lang/String;Ljava/lang/Throwable;)V", "(Ljava/lang/Throwable;)V"] {
                register("\(owner).<init>\(descriptor)") { vm, args in
                    guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                    vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
                    return .void
                }
            }
        }
        register("java.lang.StringIndexOutOfBoundsException.<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StringIndexOutOfBoundsException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable("Index out of range: \(vm.int(args, 1))")
            return .void
        }
        register("java.lang.AssertionError.<init>(Ljava/lang/Object;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("AssertionError.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.stringValue(of: vm.handle(args, 1)))
            return .void
        }
        register("java.lang.ClassNotFoundException.<init>(Ljava/lang/String;Ljava/lang/Throwable;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ClassNotFoundException.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeThrowable(vm.string(at: vm.handle(args, 1)))
            return .void
        }
        register("java.util.concurrent.CancellationException.fillInStackTrace()Ljava/lang/Throwable;") { vm, args in
            .object(vm.handle(args, 0))
        }

        // UUID descriptors with slashes, plus the two-long constructor.
        let uuid = "java.util.UUID"
        register("\(uuid).randomUUID()Ljava/util/UUID;") { vm, _ in
            .object(vm.allocateForeign(uuid, UUID().uuidString.lowercased()))
        }
        register("\(uuid).nameUUIDFromBytes([B)Ljava/util/UUID;") { vm, args in
            var bytes = Array(Insecure.MD5.hash(data: vm.byteArrayData(vm.handle(args, 0))))
            bytes[6] = (bytes[6] & 0x0F) | 0x30
            bytes[8] = (bytes[8] & 0x3F) | 0x80
            let hex = bytes.map { String(format: "%02x", Int($0)) }.joined()
            let text = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-\(hex.dropFirst(12).prefix(4))-\(hex.dropFirst(16).prefix(4))-\(hex.dropFirst(20))"
            return .object(vm.allocateForeign(uuid, text))
        }
        register("\(uuid).fromString(Ljava/lang/String;)Ljava/util/UUID;") { vm, args in
            .object(vm.allocateForeign(uuid, vm.text(args, 0).lowercased()))
        }
        register("\(uuid).<init>(JJ)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("UUID.<init>") }
            let most = UInt64(bitPattern: vm.long(args, 1))
            let least = UInt64(bitPattern: vm.long(args, 3))
            func format(_ bits: UInt64) -> String {
                let hex = String(format: "%016llx", bits)
                let a = hex.prefix(8)
                let b = hex.dropFirst(8).prefix(4)
                let c = hex.dropFirst(12).prefix(4)
                let d = hex.dropFirst(16).prefix(4)
                let e = hex.dropFirst(20)
                return "\(a)-\(b)-\(c)-\(d)-\(e)"
            }
            vm.foreign[vm.handle(args, 0)] = format(most) + format(least)
            return .void
        }
        register("\(uuid).compareTo(Ljava/util/UUID;)I") { vm, args in
            let left = vm.payload(at: vm.handle(args, 0), as: String.self) ?? ""
            let right = vm.payload(at: vm.handle(args, 1), as: String.self) ?? ""
            return .int(vm.javaCompare(left, right))
        }

        // Locale extras.
        let locale = "java.util.Locale"
        register("\(locale).getISOLanguages()[Ljava/lang/String;") { vm, _ in
            let codes = ["ar", "cs", "da", "de", "el", "en", "es", "fi", "fr", "hi", "hu", "id", "it", "ja", "ko", "nl", "no", "pl", "pt", "ro", "ru", "sk", "sv", "th", "tr", "uk", "vi", "zh"]
            return .object(vm.javaStringArray(codes))
        }
        register("\(locale).<init>(Ljava/lang/String;Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Locale.<init>") }
            let language = vm.text(args, 1)
            let country = vm.text(args, 2)
            vm.foreign[vm.handle(args, 0)] = NativeLocale(country.isEmpty ? language : "\(language)-\(country)")
            return .void
        }
        register("\(locale).<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Locale.<init>") }
            let parts = [vm.text(args, 1), vm.text(args, 2), vm.text(args, 3)].filter { !$0.isEmpty }
            vm.foreign[vm.handle(args, 0)] = NativeLocale(parts.joined(separator: "-"))
            return .void
        }
        register("\(locale).getAvailableLocales()[Ljava/util/Locale;") { vm, _ in
            let tags = ["en-US", "en-GB", "ja-JP", "ko-KR", "zh-CN", "zh-TW", "es-ES", "fr-FR", "de-DE", "pt-BR", "ru-RU", "id-ID", "tr-TR", "ar-SA"]
            let handles = tags.map { vm.allocateForeign(locale, NativeLocale($0)) }
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/util/Locale;", words: handles))))
        }
        register("\(locale).getDefault(Ljava/util/Locale$Category;)Ljava/util/Locale;") { vm, _ in
            .object(vm.allocateForeign(locale, NativeLocale("en")))
        }
        register("\(locale).toLanguageTag()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: NativeLocale.self)?.tag ?? "en"))
        }

        // java.util.Arrays binary searches and copies.
        let arrays = "java.util.Arrays"
        let binarySearches: [(String, String)] = [
            ("[B", "B"), ("[C", "C"), ("[D", "D"), ("[F", "F"), ("[J", "J"), ("[S", "S"),
            ("[I", "I"), ("[Ljava/lang/Object;", "Ljava/lang/Object;"),
        ]
        for (type, element) in binarySearches {
            register("\(arrays).binarySearch(\(type)II\(element))I") { vm, args in
                vm.coverageBinarySearch(args, type: type, comparator: 0)
            }
        }
        register("\(arrays).binarySearch([Ljava/lang/Object;IILjava/lang/Object;Ljava/util/Comparator;)I") { vm, args in
            vm.coverageBinarySearch(args, type: "[Ljava/lang/Object;", comparator: vm.handle(args, 4))
        }
        register("\(arrays).binarySearch([IIII)I") { vm, args in
            let key = vm.int(args, 4)
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .int(-1) }
            let from = min(max(Int(vm.int(args, 1)), 0), array.count)
            let to = min(max(Int(vm.int(args, 2)), from), array.count)
            var low = from
            var high = to - 1
            while low <= high {
                let middle = (low + high) / 2
                let value = Int32(bitPattern: array.words[middle])
                if value == key { return .int(Int32(middle)) }
                if value < key { low = middle + 1 } else { high = middle - 1 }
            }
            return .int(Int32(-(low + 1)))
        }
        register("\(arrays).copyOfRange([Ljava/lang/Object;IILjava/lang/Class;)[Ljava/lang/Object;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .object(0) }
            let from = min(max(Int(vm.int(args, 1)), 0), array.count)
            let to = min(max(Int(vm.int(args, 2)), from), array.count)
            let words = Array(array.words[from..<to])
            return .object(vm.allocate(.array(HeapArray(typeDescriptor: "[Ljava/lang/Object;", words: words))))
        }
        register("\(arrays).setAll([Ljava/lang/Object;Ljava/util/function/IntFunction;)V") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .void }
            let generator = vm.handle(args, 1)
            for index in 0..<array.words.count {
                if let outcome = try? vm.callLambda(generator, [.object(vm.boxedInt(Int32(index)))]),
                   case .object(let value) = outcome {
                    array.words[index] = value
                }
            }
            return .void
        }

        let collections = "java.util.Collections"
        register("\(collections).list(Ljava/util/Enumeration;)Ljava/util/ArrayList;") { vm, args in
            var items: [UInt32] = []
            if let iterator = vm.payload(at: vm.handle(args, 0), as: NativeIterator.self) {
                items = iterator.items
            }
            return .object(vm.listHandle(items))
        }
        register("\(collections).synchronizedMap(Ljava/util/Map;)Ljava/util/Map;") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("java.util.LinkedHashMap.remove(Ljava/lang/Object;Ljava/lang/Object;)Z") { vm, args in
            guard let map = vm.payload(at: vm.handle(args, 0), as: NativeMap.self) else { return .int(0) }
            let key = vm.mapKey(vm.handle(args, 1))
            if let value = map.entries[key], vm.javaObjectsEqual(value, vm.handle(args, 2)) {
                map.entries.removeValue(forKey: key)
                return .int(1)
            }
            return .int(0)
        }
        register("java.util.TreeSet.<init>(Ljava/util/Comparator;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("TreeSet.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeList()
            return .void
        }
        let abstractMap = "java.util.AbstractMap"
        register("\(abstractMap).keySet()Ljava/util/Set;") { vm, args in
            let map = try vm.map(args, 0, "AbstractMap.keySet")
            return .object(vm.listHandle(map.entries.keys.map { vm.stringHandle($0) }, className: "java.util.LinkedHashSet"))
        }
        register("\(abstractMap).values()Ljava/util/Collection;") { vm, args in
            let map = try vm.map(args, 0, "AbstractMap.values")
            return .object(vm.listHandle(Array(map.entries.values)))
        }
        register("\(abstractMap).size()I") { vm, args in
            .int(Int32(try vm.map(args, 0, "AbstractMap.size").entries.count))
        }
        register("java.util.AbstractMap$SimpleEntry.<init>(Ljava/lang/Object;Ljava/lang/Object;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SimpleEntry.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeMapEntry(key: vm.handle(args, 1), value: vm.handle(args, 2))
            return .void
        }
        let enumSet = "java.util.EnumSet"
        register("\(enumSet).allOf(Ljava/lang/Class;)Ljava/util/EnumSet;") { vm, args in
            .object(vm.listHandle([], className: enumSet))
        }
        register("\(enumSet).noneOf(Ljava/lang/Class;)Ljava/util/EnumSet;") { vm, args in
            .object(vm.listHandle([], className: enumSet))
        }
        register("\(enumSet).copyOf(Ljava/util/Collection;)Ljava/util/EnumSet;") { vm, args in
            .object(vm.listHandle(vm.broadItems(args, 0), className: enumSet))
        }
        for count in 1...3 {
            let parameters = String(repeating: "Ljava/lang/Enum;", count: count)
            register("\(enumSet).of(\(parameters))Ljava/util/EnumSet;") { vm, args in
                .object(vm.listHandle((0..<count).map { vm.handle(args, $0) }, className: enumSet))
            }
        }

        // java.util.BitSet
        let bitSet = "java.util.BitSet"
        register("\(bitSet).<init>()V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BitSet.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBitSet()
            return .void
        }
        register("\(bitSet).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("BitSet.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBitSet()
            return .void
        }
        register("\(bitSet).set(I)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits.insert(Int(vm.int(args, 1)))
            return .void
        }
        register("\(bitSet).set(I Z)V".replacingOccurrences(of: " ", with: "")) { vm, args in
            guard let set = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self) else { return .void }
            let index = Int(vm.int(args, 1))
            if vm.int(args, 2) != 0 { set.bits.insert(index) } else { set.bits.remove(index) }
            return .void
        }
        register("\(bitSet).set(II)V") { vm, args in
            guard let set = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self) else { return .void }
            let from = max(Int(vm.int(args, 1)), 0)
            let to = max(Int(vm.int(args, 2)), from)
            for index in from..<to { set.bits.insert(index) }
            return .void
        }
        register("\(bitSet).get(I)Z") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits.contains(Int(vm.int(args, 1))) == true ? 1 : 0)
        }
        register("\(bitSet).clear(I)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits.remove(Int(vm.int(args, 1)))
            return .void
        }
        register("\(bitSet).clear()V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits.removeAll()
            return .void
        }
        register("\(bitSet).cardinality()I") { vm, args in .int(Int32(vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits.count ?? 0)) }
        register("\(bitSet).isEmpty()Z") { vm, args in .int(vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits.isEmpty == true ? 1 : 0) }
        register("\(bitSet).length()I") { vm, args in
            let bits = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits ?? []
            return .int(Int32((bits.max() ?? -1) + 1))
        }
        register("\(bitSet).nextSetBit(I)I") { vm, args in
            let bits = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits ?? []
            let start = Int(vm.int(args, 1))
            return .int(Int32(bits.filter { $0 >= start }.min() ?? -1))
        }
        register("\(bitSet).nextClearBit(I)I") { vm, args in
            let bits = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits ?? []
            var index = max(Int(vm.int(args, 1)), 0)
            while bits.contains(index) { index += 1 }
            return .int(Int32(index))
        }
        register("\(bitSet).and(Ljava/util/BitSet;)V") { vm, args in
            guard let set = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self),
                  let other = vm.payload(at: vm.handle(args, 1), as: NativeBitSet.self) else { return .void }
            set.bits.formIntersection(other.bits)
            return .void
        }
        register("\(bitSet).or(Ljava/util/BitSet;)V") { vm, args in
            guard let set = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self),
                  let other = vm.payload(at: vm.handle(args, 1), as: NativeBitSet.self) else { return .void }
            set.bits.formUnion(other.bits)
            return .void
        }
        register("\(bitSet).xor(Ljava/util/BitSet;)V") { vm, args in
            guard let set = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self),
                  let other = vm.payload(at: vm.handle(args, 1), as: NativeBitSet.self) else { return .void }
            set.bits.formSymmetricDifference(other.bits)
            return .void
        }
        register("\(bitSet).andNot(Ljava/util/BitSet;)V") { vm, args in
            guard let set = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self),
                  let other = vm.payload(at: vm.handle(args, 1), as: NativeBitSet.self) else { return .void }
            set.bits.subtract(other.bits)
            return .void
        }
        register("\(bitSet).toString()Ljava/lang/String;") { vm, args in
            let bits = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits ?? []
            return .object(vm.stringHandle("{" + bits.sorted().map(String.init).joined(separator: ", ") + "}"))
        }
        register("\(bitSet).clone()Ljava/lang/Object;") { vm, args in
            let copy = NativeBitSet()
            copy.bits = vm.payload(at: vm.handle(args, 0), as: NativeBitSet.self)?.bits ?? []
            return .object(vm.allocateForeign(bitSet, copy))
        }

        // ParsePosition and DateFormat/MessageFormat.
        register("java.text.ParsePosition.<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("ParsePosition.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeParsePosition(vm.int(args, 1))
            return .void
        }
        register("java.text.ParsePosition.getIndex()I") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeParsePosition.self)?.index ?? 0)
        }
        register("java.text.ParsePosition.setIndex(I)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeParsePosition.self)?.index = vm.int(args, 1)
            return .void
        }
        register("java.text.SimpleDateFormat.parse(Ljava/lang/String;Ljava/text/ParsePosition;)Ljava/util/Date;") { vm, args in
            guard let format = vm.payload(at: vm.handle(args, 0), as: NativeSimpleDateFormat.self) else { return .object(0) }
            let text = vm.text(args, 1)
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format.pattern
            if let date = formatter.date(from: text) {
                vm.payload(at: vm.handle(args, 2), as: NativeParsePosition.self)?.index = Int32(text.count)
                return .object(vm.allocateForeign("java.util.Date", date))
            }
            vm.payload(at: vm.handle(args, 2), as: NativeParsePosition.self)?.errorIndex = 0
            return .object(0)
        }
        register("java.text.DateFormat.format(Ljava/util/Date;)Ljava/lang/String;") { vm, args in
            guard let format = vm.payload(at: vm.handle(args, 0), as: NativeSimpleDateFormat.self) else { return .object(vm.stringHandle("")) }
            let date = vm.payload(at: vm.handle(args, 1), as: Date.self) ?? Date(timeIntervalSince1970: Double(vm.long(args, 1)) / 1000)
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format.pattern
            return .object(vm.stringHandle(formatter.string(from: date)))
        }
        register("java.text.DateFormat.setTimeZone(Ljava/util/TimeZone;)V") { _, _ in .void }
        register("java.text.MessageFormat.<init>(Ljava/lang/String;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("MessageFormat.<init>") }
            vm.foreign[vm.handle(args, 0)] = vm.text(args, 1)
            return .void
        }
        register("java.text.MessageFormat.applyPattern(Ljava/lang/String;)V") { vm, args in
            vm.foreign[vm.handle(args, 0)] = vm.text(args, 1)
            return .void
        }
        register("java.text.MessageFormat.setFormats([Ljava/text/Format;)V") { _, _ in .void }
        register("java.text.MessageFormat.toPattern()Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.payload(at: vm.handle(args, 0), as: String.self) ?? ""))
        }

        // Concurrent helpers.
        let latch = "java.util.concurrent.CountDownLatch"
        register("\(latch).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("CountDownLatch.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeCountDown(vm.int(args, 1))
            return .void
        }
        register("\(latch).countDown()V") { vm, args in
            if let latch = vm.payload(at: vm.handle(args, 0), as: NativeCountDown.self), latch.count > 0 { latch.count -= 1 }
            return .void
        }
        register("\(latch).getCount()J") { vm, args in
            .long(Int64(vm.payload(at: vm.handle(args, 0), as: NativeCountDown.self)?.count ?? 0))
        }
        register("\(latch).await()V") { _, _ in .void }
        register("\(latch).await(JLjava/util/concurrent/TimeUnit;)Z") { _, _ in .int(1) }
        let task = "java.util.concurrent.FutureTask"
        register("\(task).<init>(Ljava/util/concurrent/Callable;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FutureTask.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeFutureTask(vm.handle(args, 1))
            return .void
        }
        register("\(task).run()V") { vm, args in
            guard let task = vm.payload(at: vm.handle(args, 0), as: NativeFutureTask.self), !task.done else { return .void }
            if let outcome = try? vm.call(method: "call", descriptor: "()Ljava/lang/Object;", on: task.callable) {
                task.result = vm.runtimeHandle(outcome.value)
            }
            task.done = true
            return .void
        }
        register("\(task).get()Ljava/lang/Object;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeFutureTask.self)?.result ?? 0)
        }
        register("\(task).get(JLjava/util/concurrent/TimeUnit;)Ljava/lang/Object;") { vm, args in
            .object(vm.payload(at: vm.handle(args, 0), as: NativeFutureTask.self)?.result ?? 0)
        }
        register("\(task).isDone()Z") { vm, args in
            .int(vm.payload(at: vm.handle(args, 0), as: NativeFutureTask.self)?.done == true ? 1 : 0)
        }
        register("\(task).cancel(Z)Z") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeFutureTask.self)?.done = true
            return .int(1)
        }
        let executors = "java.util.concurrent.Executors"
        for descriptor in [
            "(I)Ljava/util/concurrent/ExecutorService;",
            "(ILjava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ExecutorService;",
            "()Ljava/util/concurrent/ExecutorService;",
            "(Ljava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ExecutorService;",
            "()Ljava/util/concurrent/ScheduledExecutorService;",
            "(Ljava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ScheduledExecutorService;",
        ] {
            register("\(executors).newFixedThreadPool\(descriptor)") { vm, _ in
                .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
            }
        }
        for name in ["newFixedThreadPool", "newCachedThreadPool", "newSingleThreadExecutor", "newSingleThreadScheduledExecutor"] {
            for descriptor in ["", "(I)", "(Ljava/util/concurrent/ThreadFactory;)", "(ILjava/util/concurrent/ThreadFactory;)"] {
                register("\(executors).\(name)\(descriptor)Ljava/util/concurrent/\(name.contains("Scheduled") ? "ScheduledExecutorService" : "ExecutorService");") { vm, _ in
                    .object(vm.allocateForeign("java.util.concurrent.ExecutorService", NSNull()))
                }
            }
        }
        register("\(executors).defaultThreadFactory()Ljava/util/concurrent/ThreadFactory;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.ThreadFactory", NSNull()))
        }
        for owner in ["java.util.concurrent.Executor", "java.util.concurrent.ExecutorService"] {
            register("\(owner).execute(Ljava/lang/Runnable;)V") { vm, args in
                let runnable = vm.handle(args, 1)
                if runnable != 0 { _ = try? vm.call(method: "run", descriptor: "()V", on: runnable) }
                return .void
            }
            register("\(owner).submit(Ljava/lang/Runnable;)Ljava/util/concurrent/Future;") { vm, args in
                let runnable = vm.handle(args, 1)
                if runnable != 0 { _ = try? vm.call(method: "run", descriptor: "()V", on: runnable) }
                return .object(vm.allocateForeign("java.util.concurrent.Future", NativeBox(0)))
            }
            register("\(owner).shutdown()V") { _, _ in .void }
            register("\(owner).shutdownNow()Ljava/util/List;") { vm, _ in .object(vm.listHandle([])) }
            register("\(owner).isShutdown()Z") { _, _ in .int(0) }
        }
        register("java.util.concurrent.atomic.AtomicReferenceFieldUpdater.newUpdater(Ljava/lang/Class;Ljava/lang/Class;Ljava/lang/String;)Ljava/util/concurrent/atomic/AtomicReferenceFieldUpdater;") { vm, _ in
            .object(vm.allocateForeign("java.util.concurrent.atomic.AtomicReferenceFieldUpdater", NSNull()))
        }
        register("java.util.concurrent.atomic.AtomicReferenceFieldUpdater.compareAndSet(Ljava/lang/Object;Ljava/lang/Object;Ljava/lang/Object;)Z") { _, _ in .int(1) }
        register("java.util.concurrent.atomic.AtomicReferenceFieldUpdater.set(Ljava/lang/Object;Ljava/lang/Object;)V") { _, _ in .void }
        register("java.util.concurrent.atomic.AtomicReferenceFieldUpdater.get(Ljava/lang/Object;)Ljava/lang/Object;") { vm, _ in .object(0) }

        // Boxed primitive constructors and string constructors.
        for (owner, descriptor, kind) in [
            ("java.lang.Double", "(D)V", 2), ("java.lang.Float", "(F)V", 3),
            ("java.lang.Integer", "(I)V", 0), ("java.lang.Long", "(J)V", 1), ("java.lang.Short", "(S)V", 0),
        ] {
            register("\(owner).<init>\(descriptor)") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                switch kind {
                case 1: vm.foreign[vm.handle(args, 0)] = NativeLongBox(vm.long(args, 1))
                case 2: vm.foreign[vm.handle(args, 0)] = NativeBox(Double(vm.double(args, 1)).bitPattern != 0 ? 0 : 0)
                case 3: vm.foreign[vm.handle(args, 0)] = NativeBox(vm.float(args, 1).bitPattern)
                default: vm.foreign[vm.handle(args, 0)] = NativeBox(vm.handle(args, 1))
                }
                return .void
            }
        }
        register("java.lang.Double.<init>(D)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Double.<init>") }
            let bits = vm.double(args, 1).bitPattern
            vm.foreign[vm.handle(args, 0)] = NativeDoubleBox(Double(bitPattern: bits))
            return .void
        }
        register("java.lang.String.<init>(Ljava/lang/StringBuilder;)V") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 1))
            vm.replace(vm.handle(args, 0), with: .string(text))
            return .void
        }
        register("java.lang.String.<init>(Ljava/lang/StringBuffer;)V") { vm, args in
            let text = vm.broadSequenceText(vm.handle(args, 1))
            vm.replace(vm.handle(args, 0), with: .string(text))
            return .void
        }
        register("java.lang.String.<init>([III)V") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 1)) else {
                vm.replace(vm.handle(args, 0), with: .string(""))
                return .void
            }
            let offset = min(max(Int(vm.int(args, 2)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 3)), 0), array.words.count - offset)
            let value = vm.coverageCodepoints(array.words[offset..<(offset + count)])
            vm.replace(vm.handle(args, 0), with: .string(value))
            return .void
        }
        register("java.lang.ref.WeakReference.<init>(Ljava/lang/Object;)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("WeakReference.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBox(vm.handle(args, 1))
            return .void
        }
        register("java.lang.StackTraceElement.<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("StackTraceElement.<init>") }
            vm.foreign[vm.handle(args, 0)] = NSNull()
            return .void
        }
        register("java.lang.System.getSecurityManager()Ljava/lang/SecurityManager;") { vm, _ in .object(0) }
        register("java.lang.System.setSecurityManager(Ljava/lang/SecurityManager;)V") { _, _ in .void }
        register("java.lang.System.lineSeparator()Ljava/lang/String;") { vm, _ in .object(vm.stringHandle("\n")) }
        register("java.lang.Character.codePointCount([CII)I".replacingOccurrences(of: "Character", with: "Character")) { vm, args in
            _ = vm
            _ = args
            return .int(0)
        }
    }

    private func coverageBinarySearch(_ args: [UInt32], type: String, comparator: UInt32) -> RuntimeValue {
        guard case .array(let array)? = object(at: handle(args, 0)) else { return .int(-1) }
        let from = min(max(Int(int(args, 1)), 0), array.count)
        let to = min(max(Int(int(args, 2)), from), array.count)
        let key = handle(args, 3)
        var low = from
        var high = to - 1
        while low <= high {
            let middle = (low + high) / 2
            let offset = middle * array.wordsPerElement
            let value: UInt32
            if array.wordsPerElement == 1 {
                switch type {
                case "[B": value = boxedInt(Int32(Int8(bitPattern: UInt8(truncatingIfNeeded: array.words[offset]))))
                case "[C", "[S": value = boxedInt(Int32(Int16(truncatingIfNeeded: array.words[offset])))
                case "[I": value = boxedInt(Int32(bitPattern: array.words[offset]))
                default: value = array.words[offset]
                }
            } else {
                let lowWord = array.words[offset]
                let highWord = offset + 1 < array.words.count ? array.words[offset + 1] : 0
                let bits = UInt64(lowWord) | UInt64(highWord) << 32
                value = type == "[D" ? boxedDouble(Double(bitPattern: bits)) : boxedLong(Int64(bitPattern: bits))
            }
            let order: Int32
            if type == "[D" {
                let left = doubleOf(value)
                let right = double(args, 3)
                order = left == right ? 0 : (left < right ? -1 : 1)
            } else if type == "[J" {
                let left = longOf(value)
                let right = long(args, 3)
                order = left == right ? 0 : (left < right ? -1 : 1)
            } else if type == "[F" {
                let left = Float(bitPattern: array.words[offset])
                let right = Float(bitPattern: handle(args, 3))
                order = left == right ? 0 : (left < right ? -1 : 1)
            } else if comparator != 0 {
                order = javaCompareHandles(value, key, comparator: comparator)
            } else {
                order = javaDefaultCompare(value, key)
            }
            if order == 0 { return .int(Int32(middle)) }
            if order < 0 { low = middle + 1 } else { high = middle - 1 }
        }
        return .int(Int32(-(low + 1)))
    }

    private func coverageCodepoints(_ words: ArraySlice<UInt32>) -> String {
        var scalars = String.UnicodeScalarView()
        for word in words {
            if let scalar = Unicode.Scalar(word) { scalars.append(scalar) }
        }
        return String(scalars)
    }
}
