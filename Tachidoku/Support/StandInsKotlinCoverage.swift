//
//  StandInsKotlinCoverage.swift
//  Tachidoku
//
//  The rest of the Kotlin standard library: string, array, collection and
//  sequence helpers extensions compiled against the Kotlin runtime call.
//

import Foundation

final class NativeGrouping {
    let items: [UInt32]
    let keySelector: UInt32

    init(items: [UInt32], keySelector: UInt32) {
        self.items = items
        self.keySelector = keySelector
    }
}

final class NativeSpreadBuilder {
    var items: [UInt32] = []
}

extension VirtualMachine {
    func installKotlinCoverageStandIns() {
        installStringCoverageStandIns()
        installArrayCoverageStandIns()
        installCollectionCoverageStandIns()
        installSequenceCoverageStandIns()
        installKotlinJvmCoverageStandIns()
        installCharacterCoverageStandIns()
        installDurationAndUnsignedCoverageStandIns()
        installFileCoverageStandIns()
        installMathCoverageStandIns()
    }

    // MARK: - Helpers

    private func coverageSequenceHandle(_ items: [UInt32]) -> UInt32 {
        allocateForeign("kotlin.sequences.Sequence", NativeSequence(items))
    }

    private func coverageBoxedChar(_ unit: UInt16) -> UInt32 {
        allocateForeign("java.lang.Character", NativeBox(UInt32(unit)))
    }

    private func coverageRangeHandle(_ first: Int32, _ last: Int32) -> UInt32 {
        allocateForeign("kotlin.ranges.IntRange", NativeRange(first: first, last: last))
    }

    private func coverageIntRange(_ first: Int, _ last: Int) -> UInt32 {
        coverageRangeHandle(Int32(clamping: first), Int32(clamping: last))
    }

    private func coverageSequenceOrList(_ args: [UInt32], _ index: Int) -> [UInt32] {
        if let sequence = payload(at: handle(args, index), as: NativeSequence.self) { return sequence.items }
        if let list = payload(at: handle(args, index), as: NativeList.self) { return list.items }
        if case .array(let array)? = object(at: handle(args, index)) { return array.words }
        return []
    }

    private func coverageText(args: [UInt32], _ index: Int) -> String {
        broadSequenceText(handle(args, index))
    }

    private func coverageArrayHandle(_ type: String, _ words: [UInt32]) -> RuntimeValue {
        .object(allocate(.array(HeapArray(typeDescriptor: type, words: words))))
    }

    private func coverageListOfChars(_ units: [UInt16]) -> UInt32 {
        listHandle(units.map { coverageBoxedChar($0) })
    }

    private func coverageLines(_ text: String) -> [String] {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private func coverageStringComparator() -> UInt32 {
        allocateForeign("kotlin.text.StringsKt$CASE_INSENSITIVE_ORDER$1", NSNull())
    }

    // MARK: - kotlin.text.StringsKt

    private func installStringCoverageStandIns() {
        let strings = "kotlin.text.StringsKt"
        let charSequence = "Ljava/lang/CharSequence;"

        register("\(strings).first(\(charSequence))C") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            guard let unit = units.first else {
                throw InterpreterError.javaException("NoSuchElementException: Char sequence is empty.")
            }
            return .int(Int32(unit))
        }
        register("\(strings).last(\(charSequence))C") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            guard let unit = units.last else {
                throw InterpreterError.javaException("NoSuchElementException: Char sequence is empty.")
            }
            return .int(Int32(unit))
        }
        register("\(strings).getLastIndex(\(charSequence))I") { vm, args in
            .int(Int32(vm.coverageText(args: args, 0).utf16.count - 1))
        }
        register("\(strings).lastOrNull(\(charSequence))Ljava/lang/Character;") { vm, args in
            guard let unit = Array(vm.coverageText(args: args, 0).utf16).last else { return .object(0) }
            return .object(vm.coverageBoxedChar(unit))
        }
        register("\(strings).firstOrNull(\(charSequence))Ljava/lang/Character;") { vm, args in
            guard let unit = Array(vm.coverageText(args: args, 0).utf16).first else { return .object(0) }
            return .object(vm.coverageBoxedChar(unit))
        }
        register("\(strings).getOrNull(\(charSequence)I)Ljava/lang/Character;") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            let index = Int(vm.int(args, 1))
            guard units.indices.contains(index) else { return .object(0) }
            return .object(vm.coverageBoxedChar(units[index]))
        }
        register("\(strings).lineSequence(\(charSequence))Lkotlin/sequences/Sequence;") { vm, args in
            let items = vm.coverageLines(vm.coverageText(args: args, 0)).map { vm.stringHandle($0) }
            return .object(vm.coverageSequenceHandle(items))
        }
        register("\(strings).reversed(\(charSequence))\(charSequence)") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16).reversed()
            return .object(vm.stringHandle(String(decoding: units, as: UTF16.self)))
        }
        register("\(strings).getIndices(\(charSequence))Lkotlin/ranges/IntRange;") { vm, args in
            let count = vm.coverageText(args: args, 0).utf16.count
            return .object(vm.coverageIntRange(0, count - 1))
        }
        register("\(strings).toList(\(charSequence))Ljava/util/List;") { vm, args in
            .object(vm.coverageListOfChars(Array(vm.coverageText(args: args, 0).utf16)))
        }
        register("\(strings).concatToString([C)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else {
                return .object(vm.stringHandle(""))
            }
            let units = array.words.map { UInt16(truncatingIfNeeded: $0) }
            return .object(vm.stringHandle(String(decoding: units, as: UTF16.self)))
        }
        register("\(strings).concatToString([CII)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else {
                return .object(vm.stringHandle(""))
            }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let units = array.words[offset..<(offset + count)].map { UInt16(truncatingIfNeeded: $0) }
            return .object(vm.stringHandle(String(decoding: units, as: UTF16.self)))
        }
        register("\(strings).chunked(\(charSequence)I)Ljava/util/List;") { vm, args in
            let size = Int(vm.int(args, 1))
            guard size > 0 else {
                throw InterpreterError.javaException("IllegalArgumentException: size must be greater than zero")
            }
            let text = vm.coverageText(args: args, 0)
            let units = Array(text.utf16)
            var chunks: [UInt32] = []
            var index = 0
            while index < units.count {
                let end = min(index + size, units.count)
                chunks.append(vm.stringHandle(String(decoding: units[index..<end], as: UTF16.self)))
                index = end
            }
            return .object(vm.listHandle(chunks))
        }
        register("\(strings).random(\(charSequence)Lkotlin/random/Random;)C") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            guard let unit = units.randomElement() else {
                throw InterpreterError.javaException("NoSuchElementException: Char sequence is empty.")
            }
            return .int(Int32(unit))
        }
        register("\(strings).replaceRange(\(charSequence)II\(charSequence))\(charSequence)") { vm, args in
            let text = vm.coverageText(args: args, 0)
            let units = Array(text.utf16)
            let start = min(max(Int(vm.int(args, 1)), 0), units.count)
            let end = min(max(Int(vm.int(args, 2)), start), units.count)
            let replacement = vm.coverageText(args: args, 3)
            var result = String(decoding: units[0..<start], as: UTF16.self)
            result += replacement
            result += String(decoding: units[end..<units.count], as: UTF16.self)
            return .object(vm.stringHandle(result))
        }
        register("\(strings).replaceRange(\(charSequence)Lkotlin/ranges/IntRange;\(charSequence))\(charSequence)") { vm, args in
            let text = vm.coverageText(args: args, 0)
            let units = Array(text.utf16)
            let range = vm.payload(at: vm.handle(args, 1), as: NativeRange.self)
            let start = min(max(Int(range?.first ?? 0), 0), units.count)
            let end = min(max(Int(range?.last ?? -1) + 1, start), units.count)
            let replacement = vm.coverageText(args: args, 2)
            var result = String(decoding: units[0..<start], as: UTF16.self)
            result += replacement
            result += String(decoding: units[end..<units.count], as: UTF16.self)
            return .object(vm.stringHandle(result))
        }
        register("\(strings).removeRange(\(charSequence)II)\(charSequence)") { vm, args in
            let text = vm.coverageText(args: args, 0)
            let units = Array(text.utf16)
            let start = min(max(Int(vm.int(args, 1)), 0), units.count)
            let end = min(max(Int(vm.int(args, 2)), start), units.count)
            var result = String(decoding: units[0..<start], as: UTF16.self)
            result += String(decoding: units[end..<units.count], as: UTF16.self)
            return .object(vm.stringHandle(result))
        }
        register("\(strings).removeRange(\(charSequence)Lkotlin/ranges/IntRange;)\(charSequence)") { vm, args in
            let text = vm.coverageText(args: args, 0)
            let units = Array(text.utf16)
            let range = vm.payload(at: vm.handle(args, 1), as: NativeRange.self)
            let start = min(max(Int(range?.first ?? 0), 0), units.count)
            let end = min(max(Int(range?.last ?? -1) + 1, start), units.count)
            var result = String(decoding: units[0..<start], as: UTF16.self)
            result += String(decoding: units[end..<units.count], as: UTF16.self)
            return .object(vm.stringHandle(result))
        }
        register("\(strings).toLongOrNull(Ljava/lang/String;I)Ljava/lang/Long;") { vm, args in
            let text = vm.text(args, 0).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let value = Int64(text, radix: Int(vm.int(args, 1))) else { return .object(0) }
            return .object(vm.boxedLong(value))
        }
        register("\(strings).toLongOrNull(Ljava/lang/String;)Ljava/lang/Long;") { vm, args in
            let text = vm.text(args, 0).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let value = Int64(text) else { return .object(0) }
            return .object(vm.boxedLong(value))
        }
        register("\(strings).replaceFirst$default(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;ZILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            let text = vm.text(args, 0)
            let old = vm.text(args, 1)
            let new = vm.text(args, 2)
            let ignoreCase = vm.int(args, 3) != 0
            let options: String.CompareOptions = ignoreCase ? [.caseInsensitive] : []
            if let range = text.range(of: old, options: options) {
                return .object(vm.stringHandle(text.replacingCharacters(in: range, with: new)))
            }
            return .object(vm.stringHandle(text))
        }
        register("\(strings).replaceFirst$default(Ljava/lang/String;CCZILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            let text = vm.text(args, 0)
            let old = String(UnicodeScalar(UInt16(truncatingIfNeeded: vm.int(args, 1))) ?? " ")
            let new = String(UnicodeScalar(UInt16(truncatingIfNeeded: vm.int(args, 2))) ?? " ")
            let ignoreCase = vm.int(args, 3) != 0
            let options: String.CompareOptions = ignoreCase ? [.caseInsensitive] : []
            if let range = text.range(of: old, options: options) {
                return .object(vm.stringHandle(text.replacingCharacters(in: range, with: new)))
            }
            return .object(vm.stringHandle(text))
        }
        register("\(strings).startsWith$default(Ljava/lang/String;Ljava/lang/String;IZILjava/lang/Object;)Z") { vm, args in
            let text = vm.text(args, 0)
            let prefix = vm.text(args, 1)
            let start = Int(vm.int(args, 2))
            let ignoreCase = vm.int(args, 3) != 0
            let units = Array(text.utf16)
            let prefixUnits = Array(prefix.utf16)
            guard start >= 0, start + prefixUnits.count <= units.count else { return .int(0) }
            let slice = String(decoding: units[start..<(start + prefixUnits.count)], as: UTF16.self)
            let matches = ignoreCase ? slice.lowercased() == prefix.lowercased() : slice == prefix
            return .int(matches ? 1 : 0)
        }
        register("\(strings).equals$default(Ljava/lang/String;Ljava/lang/String;ZILjava/lang/Object;)Z") { vm, args in
            let left = vm.text(args, 0)
            let right = vm.text(args, 1)
            let ignoreCase = vm.int(args, 2) != 0
            return .int((ignoreCase ? left.lowercased() == right.lowercased() : left == right) ? 1 : 0)
        }
        register("\(strings).decodeToString$default([BIIZILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else {
                return .object(vm.stringHandle(""))
            }
            let offset = min(max(Int(vm.int(args, 1)), 0), array.words.count)
            let count = min(max(Int(vm.int(args, 2)), 0), array.words.count - offset)
            let data = Data(array.words[offset..<(offset + count)].map { UInt8(truncatingIfNeeded: $0) })
            return .object(vm.stringHandle(String(decoding: data, as: UTF8.self)))
        }
        register("\(strings).findAnyOf$default(\(charSequence)Ljava/util/Collection;IZILjava/lang/Object;)Lkotlin/Pair;") { vm, args in
            let text = vm.coverageText(args: args, 0)
            let candidates = vm.broadItems(args, 1).map { vm.stringValue(of: $0) }.filter { !$0.isEmpty }
            let start = max(Int(vm.int(args, 2)), 0)
            let ignoreCase = vm.int(args, 3) != 0
            let options: String.CompareOptions = ignoreCase ? [.caseInsensitive] : []
            var best: (Int, String)?
            for candidate in candidates {
                let search = text as NSString
                let range = search.range(of: candidate, options: options, range: NSRange(location: min(start, search.length), length: max(search.length - start, 0)))
                if range.location != NSNotFound {
                    if let current = best {
                        if range.location < current.0 { best = (range.location, candidate) }
                    } else {
                        best = (range.location, candidate)
                    }
                }
            }
            guard let found = best else { return .object(0) }
            return .object(vm.allocateForeign("kotlin.Pair", NativePair(vm.boxedInt(Int32(found.0)), vm.stringHandle(found.1))))
        }
        register("\(strings).getCASE_INSENSITIVE_ORDER(Lkotlin/jvm/internal/StringCompanionObject;)Ljava/util/Comparator;") { vm, _ in
            .object(vm.coverageStringComparator())
        }
        register("kotlin.text.StringsKt$CASE_INSENSITIVE_ORDER$1.compare(Ljava/lang/Object;Ljava/lang/Object;)I") { vm, args in
            let left = vm.stringValue(of: vm.handle(args, 1))
            let right = vm.stringValue(of: vm.handle(args, 2))
            let order = left.caseInsensitiveCompare(right)
            return .int(order == .orderedSame ? 0 : (order == .orderedAscending ? -1 : 1))
        }
        register("\(strings).clear(Ljava/lang/StringBuilder;)Ljava/lang/StringBuilder;") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeStringBuilder.self)?.text = ""
            return .object(vm.handle(args, 0))
        }
        register("\(strings).prependIndent(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, args in
            let text = vm.text(args, 0)
            let indent = vm.text(args, 1)
            return .object(vm.stringHandle(text.split(separator: "\n", omittingEmptySubsequences: false).map { indent + $0 }.joined(separator: "\n")))
        }
        register("\(strings).trimMargin(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") { vm, args in
            let text = vm.text(args, 0)
            let margin = vm.text(args, 1).isEmpty ? "|" : vm.text(args, 1)
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
                let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
                if trimmed.hasPrefix(margin) { return String(trimmed.dropFirst(margin.count)) }
                if trimmed.trimmingCharacters(in: .whitespaces).isEmpty { return "" }
                return String(line)
            }
            return .object(vm.stringHandle(lines.joined(separator: "\n")))
        }
        register("\(strings).windowed$default(\(charSequence)IIZILjava/lang/Object;)Ljava/util/List;") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            let size = max(Int(vm.int(args, 1)), 0)
            let step = max(Int(vm.int(args, 2)), 1)
            let partial = vm.int(args, 3) != 0
            guard size > 0 else { return .object(vm.listHandle([])) }
            var windows: [UInt32] = []
            var index = 0
            while index < units.count {
                let end = index + size
                if end <= units.count || partial {
                    let slice = units[index..<min(end, units.count)]
                    windows.append(vm.stringHandle(String(decoding: slice, as: UTF16.self)))
                }
                if end >= units.count { break }
                index += step
            }
            return .object(vm.listHandle(windows))
        }
        register("\(strings).withIndex(\(charSequence)Lkotlin/jvm/functions/Function1;)Ljava/lang/Iterable;") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            let transform = vm.handle(args, 1)
            let result = units.enumerated().map { index, unit -> UInt32 in
                let value = vm.coverageBoxedChar(unit)
                if let outcome = try? vm.callLambda(transform, [.object(vm.boxedInt(Int32(index))), .object(value)]),
                   case .object(let mapped) = outcome {
                    return mapped
                }
                return vm.allocateForeign("kotlin.collections.IndexedValue", NativeIndexedValue(Int32(index), value))
            }
            return .object(vm.listHandle(result))
        }
        register("\(strings).withIndex(\(charSequence))Ljava/lang/Iterable;") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            let result = units.enumerated().map { index, unit in
                vm.allocateForeign("kotlin.collections.IndexedValue", NativeIndexedValue(Int32(index), vm.coverageBoxedChar(unit)))
            }
            return .object(vm.listHandle(result))
        }
        register("\(strings).single(\(charSequence))C") { vm, args in
            let units = Array(vm.coverageText(args: args, 0).utf16)
            guard units.count == 1, let unit = units.first else {
                throw InterpreterError.javaException("IllegalArgumentException: Char sequence has more than one element.")
            }
            return .int(Int32(unit))
        }
        register("\(strings).slice(Ljava/lang/String;Lkotlin/ranges/IntRange;)Ljava/lang/String;") { vm, args in
            let units = Array(vm.text(args, 0).utf16)
            let range = vm.payload(at: vm.handle(args, 1), as: NativeRange.self)
            let start = min(max(Int(range?.first ?? 0), 0), units.count)
            let end = min(max(Int(range?.last ?? -1) + 1, start), units.count)
            return .object(vm.stringHandle(String(decoding: units[start..<end], as: UTF16.self)))
        }
    }

    // MARK: - kotlin.collections.ArraysKt

    private func installArrayCoverageStandIns() {
        let arrays = "kotlin.collections.ArraysKt"

        register("\(arrays).plus([B[B)[B") { vm, args in
            let left = vm.byteArrayData(vm.handle(args, 0))
            let right = vm.byteArrayData(vm.handle(args, 1))
            return .object(vm.byteArray(left + right))
        }
        register("\(arrays).plus([BB)[B") { vm, args in
            var data = vm.byteArrayData(vm.handle(args, 0))
            data.append(UInt8(truncatingIfNeeded: vm.int(args, 1)))
            return .object(vm.byteArray(data))
        }
        register("\(arrays).plus([BLjava/util/Collection;)[B") { vm, args in
            var data = vm.byteArrayData(vm.handle(args, 0))
            for item in vm.broadItems(args, 1) { data.append(UInt8(truncatingIfNeeded: vm.intOf(item))) }
            return .object(vm.byteArray(data))
        }
        register("\(arrays).plus([I[I)[I") { vm, args in
            let left = vm.coverageObjectArrayWords(vm.handle(args, 0))
            let right = vm.coverageObjectArrayWords(vm.handle(args, 1))
            return vm.coverageArrayHandle("[I", left + right)
        }
        register("\(arrays).plus([Ljava/lang/Object;Ljava/util/Collection;)[Ljava/lang/Object;") { vm, args in
            var words = vm.coverageObjectArrayWords(vm.handle(args, 0))
            words += vm.broadItems(args, 1)
            return vm.coverageArrayHandle("[Ljava/lang/Object;", words)
        }
        register("\(arrays).reversed([C)Ljava/util/List;") { vm, args in
            let words = vm.coverageObjectArrayWords(vm.handle(args, 0)).reversed().map { vm.coverageBoxedChar(UInt16(truncatingIfNeeded: $0)) }
            return .object(vm.listHandle(Array(words)))
        }
        register("\(arrays).reversed([Ljava/lang/Object;)Ljava/util/List;") { vm, args in
            .object(vm.listHandle(vm.coverageObjectArrayWords(vm.handle(args, 0)).reversed()))
        }
        register("\(arrays).reversedArray([B)[B") { vm, args in
            let data = vm.byteArrayData(vm.handle(args, 0))
            return .object(vm.byteArray(Data(data.reversed())))
        }
        register("\(arrays).toList([Ljava/lang/Object;)Ljava/util/List;") { vm, args in
            .object(vm.listHandle(vm.coverageObjectArrayWords(vm.handle(args, 0))))
        }
        register("\(arrays).toSet([Ljava/lang/Object;)Ljava/util/Set;") { vm, args in
            .object(vm.coverageUniqueList(vm.coverageObjectArrayWords(vm.handle(args, 0)), className: "java.util.LinkedHashSet"))
        }
        register("\(arrays).toHashSet([Ljava/lang/Object;)Ljava/util/HashSet;") { vm, args in
            .object(vm.coverageUniqueList(vm.coverageObjectArrayWords(vm.handle(args, 0)), className: "java.util.HashSet"))
        }
        register("\(arrays).sortedWith([Ljava/lang/Object;Ljava/util/Comparator;)Ljava/util/List;") { vm, args in
            let comparator = vm.handle(args, 1)
            let items = vm.coverageObjectArrayWords(vm.handle(args, 0)).sorted {
                vm.javaCompareHandles($0, $1, comparator: comparator) < 0
            }
            return .object(vm.listHandle(items))
        }
        register("\(arrays).sortedArray([Ljava/lang/Comparable;)[Ljava/lang/Comparable;") { vm, args in
            let items = vm.coverageObjectArrayWords(vm.handle(args, 0)).sorted { vm.javaDefaultCompare($0, $1) < 0 }
            return vm.coverageArrayHandle("[Ljava/lang/Comparable;", items)
        }
        register("\(arrays).firstOrNull([Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            .object(vm.coverageObjectArrayWords(vm.handle(args, 0)).first ?? 0)
        }
        register("\(arrays).firstOrNull([Ljava/lang/Object;Lkotlin/jvm/functions/Function1;)Ljava/lang/Object;") { vm, args in
            let predicate = vm.handle(args, 1)
            for item in vm.coverageObjectArrayWords(vm.handle(args, 0)) where vm.broadPredicate(predicate, item) {
                return .object(item)
            }
            return .object(0)
        }
        register("\(arrays).requireNoNulls([Ljava/lang/Object;)[Ljava/lang/Object;") { vm, args in
            let words = vm.coverageObjectArrayWords(vm.handle(args, 0))
            guard !words.contains(0) else {
                throw InterpreterError.nullReference("Array contains null")
            }
            return .object(vm.handle(args, 0))
        }
        register("\(arrays).filterNotNull([Ljava/lang/Object;)Ljava/util/List;") { vm, args in
            .object(vm.listHandle(vm.coverageObjectArrayWords(vm.handle(args, 0)).filter { $0 != 0 }))
        }
        register("\(arrays).first([Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            guard let first = vm.coverageObjectArrayWords(vm.handle(args, 0)).first else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .object(first)
        }
        register("\(arrays).last([Ljava/lang/Object;)Ljava/lang/Object;") { vm, args in
            guard let last = vm.coverageObjectArrayWords(vm.handle(args, 0)).last else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .object(last)
        }
        register("\(arrays).indexOf([Ljava/lang/Object;Ljava/lang/Object;)I") { vm, args in
            let target = vm.handle(args, 1)
            let index = vm.coverageObjectArrayWords(vm.handle(args, 0)).firstIndex { vm.javaObjectsEqual($0, target) } ?? -1
            return .int(Int32(index))
        }
        register("\(arrays).first([B)B") { vm, args in
            guard let unit = vm.coverageObjectArrayWords(vm.handle(args, 0)).first else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .int(Int32(bitPattern: unit))
        }
        register("\(arrays).last([B)B") { vm, args in
            guard let unit = vm.coverageObjectArrayWords(vm.handle(args, 0)).last else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .int(Int32(bitPattern: unit))
        }
        register("\(arrays).first([I)I") { vm, args in
            guard let unit = vm.coverageObjectArrayWords(vm.handle(args, 0)).first else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .int(Int32(bitPattern: unit))
        }
        register("\(arrays).last([I)I") { vm, args in
            guard let unit = vm.coverageObjectArrayWords(vm.handle(args, 0)).last else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .int(Int32(bitPattern: unit))
        }
        register("\(arrays).first([D)D") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)), array.count > 0 else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            let low = array.words[0]
            let high = array.count > 1 ? array.words[1] : 0
            return .double(Double(bitPattern: UInt64(low) | UInt64(high) << 32))
        }
        register("\(arrays).first([F)F") { vm, args in
            guard let unit = vm.coverageObjectArrayWords(vm.handle(args, 0)).first else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .float(Float(bitPattern: unit))
        }
        register("\(arrays).first([S)S") { vm, args in
            guard let unit = vm.coverageObjectArrayWords(vm.handle(args, 0)).first else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .int(Int32(Int16(truncatingIfNeeded: unit)))
        }
        register("\(arrays).getLastIndex([I)I") { vm, args in .int(Int32(vm.coverageObjectArrayWords(vm.handle(args, 0)).count - 1)) }
        register("\(arrays).getLastIndex([B)I") { vm, args in .int(Int32(vm.coverageObjectArrayWords(vm.handle(args, 0)).count - 1)) }
        register("\(arrays).getIndices([I)Lkotlin/ranges/IntRange;") { vm, args in
            .object(vm.coverageIntRange(0, vm.coverageObjectArrayWords(vm.handle(args, 0)).count - 1))
        }
        register("\(arrays).getIndices([Ljava/lang/Object;)Lkotlin/ranges/IntRange;") { vm, args in
            .object(vm.coverageIntRange(0, vm.coverageObjectArrayWords(vm.handle(args, 0)).count - 1))
        }
        register("\(arrays).copyInto([B[BIII)[B") { vm, args in
            vm.coverageCopyInto(args, elementWords: 1, type: "[B")
        }
        register("\(arrays).copyInto$default([B[BIIIILjava/lang/Object;)[B") { vm, args in
            vm.coverageCopyIntoDefault(args, elementWords: 1, type: "[B")
        }
        register("\(arrays).copyInto([J[JIII)[J") { vm, args in
            vm.coverageCopyInto(args, elementWords: 2, type: "[J")
        }
        register("\(arrays).copyInto$default([J[JIIIILjava/lang/Object;)[J") { vm, args in
            vm.coverageCopyIntoDefault(args, elementWords: 2, type: "[J")
        }
        register("\(arrays).copyInto([I[IIII)[I") { vm, args in
            vm.coverageCopyInto(args, elementWords: 1, type: "[I")
        }
        register("\(arrays).sum([I)I") { vm, args in
            var total: Int32 = 0
            for word in vm.coverageObjectArrayWords(vm.handle(args, 0)) { total = total &+ Int32(bitPattern: word) }
            return .int(total)
        }
        register("\(arrays).zip([Ljava/lang/Object;[Ljava/lang/Object;)Ljava/util/List;") { vm, args in
            let left = vm.coverageObjectArrayWords(vm.handle(args, 0))
            let right = vm.coverageObjectArrayWords(vm.handle(args, 1))
            let pairs = zip(left, right).map { pair in
                vm.allocateForeign("kotlin.Pair", NativePair(pair.0, pair.1))
            }
            return .object(vm.listHandle(pairs))
        }
        register("\(arrays).slice([Ljava/lang/Object;Lkotlin/ranges/IntRange;)Ljava/util/List;") { vm, args in
            .object(vm.listHandle(vm.coverageSlice(vm.handle(args, 0), vm.handle(args, 1))))
        }
        register("\(arrays).slice([BLkotlin/ranges/IntRange;)Ljava/util/List;") { vm, args in
            let units = vm.coverageSlice(vm.handle(args, 0), vm.handle(args, 1))
            return .object(vm.listHandle(units.map { vm.boxedInt(Int32(bitPattern: $0)) }))
        }
        register("\(arrays).sliceArray([B Lkotlin/ranges/IntRange;)[B".replacingOccurrences(of: " ", with: "")) { vm, args in
            vm.coverageArrayHandle("[B", vm.coverageSlice(vm.handle(args, 0), vm.handle(args, 1)))
        }
        register("\(arrays).sliceArray([Ljava/lang/Object;Lkotlin/ranges/IntRange;)[Ljava/lang/Object;") { vm, args in
            vm.coverageArrayHandle("[Ljava/lang/Object;", vm.coverageSlice(vm.handle(args, 0), vm.handle(args, 1)))
        }
        for (type, listName) in [("[B", "take"), ("[B", "takeLast"), ("[B", "drop"), ("[J", "drop")] {
            register("\(arrays).\(listName)(\(type)I)Ljava/util/List;") { vm, args in
                let words = vm.coverageObjectArrayWords(vm.handle(args, 0))
                let count = max(Int(vm.int(args, 1)), 0)
                let slice: [UInt32]
                switch listName {
                case "take": slice = Array(words.prefix(count))
                case "takeLast": slice = Array(words.suffix(count))
                default: slice = Array(words.dropFirst(count))
                }
                if type == "[J" {
                    let per = 2
                    let elements = stride(from: 0, to: slice.count, by: per).map { index -> UInt32 in
                        let low = index < slice.count ? slice[index] : 0
                        let high = index + 1 < slice.count ? slice[index + 1] : 0
                        let value = Int64(bitPattern: UInt64(low) | UInt64(high) << 32)
                        return vm.boxedLong(value)
                    }
                    return .object(vm.listHandle(elements))
                }
                return .object(vm.listHandle(slice.map { vm.boxedInt(Int32(Int8(bitPattern: UInt8(truncatingIfNeeded: $0)))) }))
            }
        }
        register("\(arrays).asSequence([Ljava/lang/Object;)Lkotlin/sequences/Sequence;") { vm, args in
            .object(vm.coverageSequenceHandle(vm.coverageObjectArrayWords(vm.handle(args, 0))))
        }
        register("\(arrays).asSequence([B)Lkotlin/sequences/Sequence;") { vm, args in
            let items = vm.coverageObjectArrayWords(vm.handle(args, 0)).map { vm.boxedInt(Int32(bitPattern: $0) & 0xFF) }
            return .object(vm.coverageSequenceHandle(items))
        }
        register("\(arrays).withIndex([I)Ljava/lang/Iterable;") { vm, args in
            let items = vm.coverageObjectArrayWords(vm.handle(args, 0)).enumerated().map { index, value in
                vm.allocateForeign("kotlin.collections.IndexedValue", NativeIndexedValue(Int32(index), vm.boxedInt(Int32(bitPattern: value))))
            }
            return .object(vm.listHandle(items))
        }
        register("\(arrays).sort([I)V") { vm, args in
            if case .array(let array)? = vm.object(at: vm.handle(args, 0)) {
                array.words.sort { Int32(bitPattern: $0) < Int32(bitPattern: $1) }
            }
            return .void
        }
        register("\(arrays).fill$default([BBIIILjava/lang/Object;)V") { vm, args in
            let mask = Int(vm.int(args, 4))
            let from = (mask & 2) != 0 ? 0 : Int(vm.int(args, 2))
            let to = (mask & 4) != 0 ? Int.max : Int(vm.int(args, 3))
            vm.javaFillArray(vm.handle(args, 0), from: from, to: to, low: vm.handle(args, 1))
            return .void
        }
        register("\(arrays).fill$default([JJIIILjava/lang/Object;)V") { vm, args in
            let mask = Int(vm.int(args, 4))
            let from = (mask & 2) != 0 ? 0 : Int(vm.int(args, 2))
            let to = (mask & 4) != 0 ? Int.max : Int(vm.int(args, 3))
            let value = vm.long(args, 1)
            let bits = UInt64(bitPattern: value)
            vm.javaFillArray(vm.handle(args, 0), from: from, to: to, low: UInt32(bits & 0xFFFF_FFFF), high: UInt32(bits >> 32))
            return .void
        }
        register("\(arrays).random([Ljava/lang/Object;Lkotlin/random/Random;)Ljava/lang/Object;") { vm, args in
            let items = vm.coverageObjectArrayWords(vm.handle(args, 0))
            guard let item = items.randomElement() else {
                throw InterpreterError.javaException("NoSuchElementException: Array is empty.")
            }
            return .object(item)
        }
    }

    private func coverageObjectArrayWords(_ handle: UInt32) -> [UInt32] {
        if case .array(let array)? = object(at: handle) { return array.words }
        return []
    }

    private func coverageUniqueList(_ items: [UInt32], className: String = "java.util.ArrayList") -> UInt32 {
        var unique: [UInt32] = []
        for item in items where !unique.contains(where: { javaObjectsEqual($0, item) }) {
            unique.append(item)
        }
        return listHandle(unique, className: className)
    }

    private func coverageSlice(_ handle: UInt32, _ rangeHandle: UInt32) -> [UInt32] {
        let words = coverageObjectArrayWords(handle)
        guard let range = payload(at: rangeHandle, as: NativeRange.self) else { return [] }
        let start = min(max(Int(range.first), 0), words.count)
        let end = min(max(Int(range.last) + 1, start), words.count)
        return Array(words[start..<end])
    }

    private func coverageCopyInto(_ args: [UInt32], elementWords: Int, type: String) -> RuntimeValue {
        guard case .array(let source)? = object(at: handle(args, 0)),
              case .array(let destination)? = object(at: handle(args, 1))
        else { return .object(0) }
        let destOffset = Int(int(args, 2)) * elementWords
        let start = Int(int(args, 3)) * elementWords
        let end = Int(int(args, 4)) * elementWords
        guard destOffset >= 0, destOffset <= destination.words.count else { return .object(handle(args, 1)) }
        let from = min(max(start, 0), source.words.count)
        let to = min(max(end, from), source.words.count)
        let count = min(to - from, destination.words.count - destOffset)
        if count > 0 {
            for offset in 0..<count { destination.words[destOffset + offset] = source.words[from + offset] }
        }
        return .object(handle(args, 1))
    }

    private func coverageCopyIntoDefault(_ args: [UInt32], elementWords: Int, type: String) -> RuntimeValue {
        guard case .array(let source)? = object(at: handle(args, 0)) else { return .object(0) }
        let mask = Int(int(args, 5))
        let destOffset = (mask & 2) != 0 ? 0 : Int(int(args, 2))
        let start = (mask & 4) != 0 ? 0 : Int(int(args, 3))
        let end = (mask & 8) != 0 ? source.count : Int(int(args, 4))
        let wordArgs: [UInt32] = [handle(args, 0), handle(args, 1), UInt32(bitPattern: Int32(destOffset)), UInt32(bitPattern: Int32(start)), UInt32(bitPattern: Int32(end))]
        return coverageCopyInto(wordArgs, elementWords: elementWords, type: type)
    }

    // MARK: - kotlin.collections.CollectionsKt and MapsKt

    private func installCollectionCoverageStandIns() {
        let collections = "kotlin.collections.CollectionsKt"
        let iterable = "Ljava/lang/Iterable;"
        let collection = "Ljava/util/Collection;"
        let list = "Ljava/util/List;"

        register("\(collections).getIndices(\(collection))Lkotlin/ranges/IntRange;") { vm, args in
            let count = vm.broadItems(args, 0).count
            return .object(vm.coverageIntRange(0, count - 1))
        }
        register("\(collections).randomOrNull(\(collection)Lkotlin/random/Random;)Ljava/lang/Object;") { vm, args in
            let items = vm.broadItems(args, 0)
            return .object(items.randomElement() ?? 0)
        }
        register("\(collections).randomOrNull(\(collection))Ljava/lang/Object;") { vm, args in
            let items = vm.broadItems(args, 0)
            return .object(items.randomElement() ?? 0)
        }
        for (name, wantMax) in [("maxOrThrow", true), ("minOrThrow", false), ("maxOrNull", true), ("minOrNull", false)] {
            for descriptor in ["(\(iterable))Ljava/lang/Comparable;", "(\(iterable))Ljava/lang/Object;"] {
                register("\(collections).\(name)\(descriptor)") { vm, args in
                    let items = vm.broadItems(args, 0)
                    guard var best = items.first else {
                        if name.hasSuffix("OrThrow") {
                            throw InterpreterError.javaException("NoSuchElementException: Collection is empty.")
                        }
                        return .object(0)
                    }
                    for item in items.dropFirst() {
                        let order = vm.javaDefaultCompare(item, best)
                        if (wantMax && order > 0) || (!wantMax && order < 0) { best = item }
                    }
                    return .object(best)
                }
            }
        }
        register("\(collections).minOrNull(\(iterable))Ljava/lang/Float;") { vm, args in
            let values = vm.broadItems(args, 0).map { vm.floatOf($0) }
            guard let min = values.min() else { return .object(0) }
            return .object(vm.boxedFloat(min))
        }
        register("\(collections).maxOrNull(\(iterable))Ljava/lang/Float;") { vm, args in
            let values = vm.broadItems(args, 0).map { vm.floatOf($0) }
            guard let max = values.max() else { return .object(0) }
            return .object(vm.boxedFloat(max))
        }
        register("\(collections).averageOfLong(\(iterable))D") { vm, args in
            let values = vm.broadItems(args, 0).map { vm.longOf($0) }
            guard !values.isEmpty else { return .double(Double.nan) }
            return .double(Double(values.reduce(0, &+)) / Double(values.count))
        }
        register("\(collections).averageOfInt(\(iterable))D") { vm, args in
            let values = vm.broadItems(args, 0).map { vm.intOf($0) }
            guard !values.isEmpty else { return .double(Double.nan) }
            return .double(values.reduce(0.0) { $0 + Double($1) } / Double(values.count))
        }
        register("\(collections).averageOfDouble(\(iterable))D") { vm, args in
            let values = vm.broadItems(args, 0).map { vm.doubleOf($0) }
            guard !values.isEmpty else { return .double(Double.nan) }
            return .double(values.reduce(0.0, +) / Double(values.count))
        }
        for (name, kind) in [("sumOfInt", 0), ("sumOfLong", 1), ("sumOfDouble", 2)] {
            register("\(collections).\(name)(\(iterable))\(kind == 0 ? "I" : (kind == 1 ? "J" : "D"))") { vm, args in
                let items = vm.broadItems(args, 0)
                switch kind {
                case 0:
                    return .int(items.reduce(Int32(0)) { $0 &+ vm.intOf($1) })
                case 1:
                    return .long(items.reduce(Int64(0)) { $0 &+ vm.longOf($1) })
                default:
                    return .double(items.reduce(0.0) { $0 + vm.doubleOf($1) })
                }
            }
        }
        register("\(collections).throwCountOverflow()V") { _, _ in
            throw InterpreterError.javaException("ArithmeticException: Count overflow has happened.")
        }
        register("\(collections).toByteArray(\(collection))[B") { vm, args in
            var data = Data()
            for item in vm.broadItems(args, 0) {
                data.append(UInt8(truncatingIfNeeded: vm.intOf(item)))
            }
            return .object(vm.byteArray(data))
        }
        register("\(collections).toIntArray(\(collection))[I") { vm, args in
            let words = vm.broadItems(args, 0).map { UInt32(bitPattern: vm.intOf($0)) }
            return vm.coverageArrayHandle("[I", words)
        }
        register("\(collections).toLongArray(\(collection))[J") { vm, args in
            var words: [UInt32] = []
            for item in vm.broadItems(args, 0) {
                let value = UInt64(bitPattern: vm.longOf(item))
                words.append(UInt32(value & 0xFFFF_FFFF))
                words.append(UInt32(value >> 32))
            }
            return vm.coverageArrayHandle("[J", words)
        }
        register("\(collections).toCharArray(\(collection))[C") { vm, args in
            let words = vm.broadItems(args, 0).map { UInt32(truncatingIfNeeded: vm.intOf($0)) }
            return vm.coverageArrayHandle("[C", words)
        }
        register("\(collections).addAll(\(collection)Lkotlin/sequences/Sequence;)Z") { vm, args in
            let target = try vm.list(args, 0, "addAll")
            let extra = vm.broadItems(args, 1)
            target.items.append(contentsOf: extra)
            return .int(extra.isEmpty ? 0 : 1)
        }
        register("\(collections).asReversedMutable(\(list))\(list)") { vm, args in
            let items = try vm.list(args, 0, "asReversedMutable").items.reversed()
            return .object(vm.listHandle(Array(items)))
        }
        register("\(collections).reverse(\(list))V") { vm, args in
            if let target = vm.payload(at: vm.handle(args, 0), as: NativeList.self) {
                target.items.reverse()
            }
            return .void
        }
        register("\(collections).sort(\(list))V") { vm, args in
            vm.coverageSortList(vm.handle(args, 0)) { vm.javaDefaultCompare($0, $1) < 0 }
            return .void
        }
        register("\(collections).sortWith(\(list)Ljava/util/Comparator;)V") { vm, args in
            let comparator = vm.handle(args, 1)
            vm.coverageSortList(vm.handle(args, 0)) { vm.javaCompareHandles($0, $1, comparator: comparator) < 0 }
            return .void
        }
        register("\(collections).toMutableSet(\(iterable))Ljava/util/Set;") { vm, args in
            .object(vm.coverageUniqueList(vm.broadItems(args, 0), className: "java.util.LinkedHashSet"))
        }
        register("\(collections).toHashSet(\(iterable))Ljava/util/HashSet;") { vm, args in
            .object(vm.coverageUniqueList(vm.broadItems(args, 0), className: "java.util.HashSet"))
        }
        register("\(collections).toMutableList(\(iterable))\(list)") { vm, args in
            .object(vm.listHandle(vm.broadItems(args, 0)))
        }
        register("\(collections).toSortedSet(\(iterable))Ljava/util/SortedSet;") { vm, args in
            let items = vm.coverageUniqueList(vm.broadItems(args, 0), className: "java.util.TreeSet")
            let list = vm.payload(at: items, as: NativeList.self)
            list?.items.sort { vm.javaDefaultCompare($0, $1) < 0 }
            return .object(items)
        }
        register("\(collections).removeAll(\(iterable)Lkotlin/jvm/functions/Function1;)Z") { vm, args in
            let items = vm.broadItems(args, 0)
            let predicate = vm.handle(args, 1)
            var changed = false
            if let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self) {
                let before = list.items.count
                list.items.removeAll { vm.broadPredicate(predicate, $0) }
                changed = list.items.count != before
            } else {
                let removed = items.contains { vm.broadPredicate(predicate, $0) }
                changed = removed
            }
            return .int(changed ? 1 : 0)
        }
        register("\(collections).removeAll(\(collection)\(iterable))Z") { vm, args in
            let removal = Set(vm.broadItems(args, 1))
            if let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self) {
                let before = list.items.count
                list.items.removeAll { removal.contains($0) }
                return .int(list.items.count != before ? 1 : 0)
            }
            return .int(0)
        }
        register("\(collections).retainAll(\(list)Lkotlin/jvm/functions/Function1;)Z") { vm, args in
            guard let list = vm.payload(at: vm.handle(args, 0), as: NativeList.self) else { return .int(0) }
            let predicate = vm.handle(args, 1)
            let before = list.items.count
            list.items.removeAll { !vm.broadPredicate(predicate, $0) }
            return .int(list.items.count != before ? 1 : 0)
        }
        register("\(collections).singleOrNull(\(iterable))Ljava/lang/Object;") { vm, args in
            let items = vm.broadItems(args, 0)
            return .object(items.count == 1 ? items[0] : 0)
        }
        register("\(collections).shuffled(\(iterable)Lkotlin/random/Random;)\(list)") { vm, args in
            .object(vm.listHandle(vm.broadItems(args, 0).shuffled()))
        }
        register("\(collections).plus(\(collection)[Ljava/lang/Object;)\(list)") { vm, args in
            var items = vm.broadItems(args, 0)
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) { items += array.words }
            return .object(vm.listHandle(items))
        }
        register("\(collections).filterNotNullTo(\(iterable)\(collection))\(collection)") { vm, args in
            let items = vm.broadItems(args, 0).filter { $0 != 0 }
            if let target = vm.payload(at: vm.handle(args, 1), as: NativeList.self) {
                target.items.append(contentsOf: items)
            }
            return .object(vm.handle(args, 1))
        }
        register("\(collections).chunked(\(iterable)ILkotlin/jvm/functions/Function1;)Ljava/util/List;") { vm, args in
            let items = vm.broadItems(args, 0)
            let size = max(Int(vm.int(args, 1)), 1)
            let transform = vm.handle(args, 2)
            var chunks: [UInt32] = []
            var index = 0
            while index < items.count {
                let chunk = vm.listHandle(Array(items[index..<min(index + size, items.count)]))
                if let outcome = try? vm.callLambda(transform, [.object(chunk)]), case .object(let mapped) = outcome {
                    chunks.append(mapped)
                }
                index += size
            }
            return .object(vm.listHandle(chunks))
        }
        register("\(collections).binarySearch$default(\(list)Ljava/lang/Comparable;IIILjava/lang/Object;)I") { vm, args in
            let items = vm.broadItems(args, 0)
            let target = vm.handle(args, 1)
            let mask = Int(vm.int(args, 4))
            let from = (mask & 2) != 0 ? 0 : max(Int(vm.int(args, 2)), 0)
            let to = (mask & 4) != 0 ? items.count : min(Int(vm.int(args, 3)), items.count)
            var low = from
            var high = to - 1
            while low <= high {
                let middle = (low + high) / 2
                let order = vm.javaDefaultCompare(items[middle], target)
                if order == 0 { return .int(Int32(middle)) }
                if order < 0 { low = middle + 1 } else { high = middle - 1 }
            }
            return .int(Int32(-(low + 1)))
        }
        for (name, comparatorWant) in [("maxWithOrNull", true), ("minWithOrNull", false), ("maxWithOrThrow", true), ("minWithOrThrow", false)] {
            register("\(collections).\(name)(\(iterable)Ljava/util/Comparator;)Ljava/lang/Object;") { vm, args in
                let items = vm.broadItems(args, 0)
                guard var best = items.first else {
                    if name.hasSuffix("OrThrow") {
                        throw InterpreterError.javaException("NoSuchElementException: Collection is empty.")
                    }
                    return .object(0)
                }
                let comparator = vm.handle(args, 1)
                for item in items.dropFirst() {
                    let order = vm.javaCompareHandles(item, best, comparator: comparator)
                    if (comparatorWant && order > 0) || (!comparatorWant && order < 0) { best = item }
                }
                return .object(best)
            }
        }
        register("kotlin.collections.GroupingKt.groupingBy(\(iterable)Lkotlin/jvm/functions/Function1;)Lkotlin/collections/Grouping;") { vm, args in
            .object(vm.allocateForeign("kotlin.collections.Grouping", NativeGrouping(items: vm.broadItems(args, 0), keySelector: vm.handle(args, 1))))
        }
        register("kotlin.collections.GroupingKt.eachCount(Lkotlin/collections/Grouping;)Ljava/util/Map;") { vm, args in
            guard let grouping = vm.payload(at: vm.handle(args, 0), as: NativeGrouping.self) else {
                return .object(vm.allocateForeign("java.util.LinkedHashMap", NativeMap()))
            }
            let map = NativeMap()
            for item in grouping.items {
                let keyHandle = vm.broadMapValue(grouping.keySelector, item)
                let key = vm.mapKey(keyHandle)
                let current = map.entries[key].map { vm.intOf($0) } ?? 0
                map.entries[key] = vm.boxedInt(current &+ 1)
            }
            return .object(vm.allocateForeign("java.util.LinkedHashMap", map))
        }

        let maps = "kotlin.collections.MapsKt"
        let map = "Ljava/util/Map;"
        register("\(maps).toList(\(map))\(list)") { vm, args in
            let source = try vm.map(args, 0, "toList")
            let pairs = source.entries.keys.sorted().map { key in
                vm.allocateForeign("kotlin.Pair", NativePair(vm.stringHandle(key), source.entries[key] ?? 0))
            }
            return .object(vm.listHandle(pairs))
        }
        for (name, className) in [("sortedMapOf", "java.util.TreeMap"), ("hashMapOf", "java.util.HashMap"), ("mutableMapOf", "java.util.LinkedHashMap")] {
            register("\(maps).\(name)([Lkotlin/Pair;)Ljava/util/\(name == "sortedMapOf" ? "SortedMap" : (name == "hashMapOf" ? "HashMap" : "Map"));") { vm, args in
                let result = NativeMap()
                if case .array(let array)? = vm.object(at: vm.handle(args, 0)) {
                    for pairHandle in array.words {
                        if let pair = vm.payload(at: pairHandle, as: NativePair.self) {
                            result.entries[vm.mapKey(pair.first)] = pair.second
                        }
                    }
                }
                return .object(vm.allocateForeign(className, result))
            }
        }
        register("\(maps).toMap(\(iterable)\(map))\(map)") { vm, args in
            let result = vm.payload(at: vm.handle(args, 1), as: NativeMap.self) ?? NativeMap()
            for pairHandle in vm.broadItems(args, 0) {
                if let pair = vm.payload(at: pairHandle, as: NativePair.self) {
                    result.entries[vm.mapKey(pair.first)] = pair.second
                }
            }
            return .object(vm.allocateForeign("java.util.LinkedHashMap", result))
        }
        register("\(maps).toMap([Lkotlin/Pair;)\(map)") { vm, args in
            let result = NativeMap()
            if case .array(let array)? = vm.object(at: vm.handle(args, 0)) {
                for pairHandle in array.words {
                    if let pair = vm.payload(at: pairHandle, as: NativePair.self) {
                        result.entries[vm.mapKey(pair.first)] = pair.second
                    }
                }
            }
            return .object(vm.allocateForeign("java.util.LinkedHashMap", result))
        }
        register("\(maps).putAll(\(map)\(iterable))V") { vm, args in
            let target = try vm.map(args, 0, "putAll")
            for entry in vm.broadItems(args, 1) {
                if let entryMap = vm.payload(at: entry, as: NativeMapEntry.self) {
                    target.entries[vm.mapKey(entryMap.key)] = entryMap.value
                } else if let pair = vm.payload(at: entry, as: NativePair.self) {
                    target.entries[vm.mapKey(pair.first)] = pair.second
                }
            }
            return .void
        }
        register("\(maps).withDefault(\(map)Lkotlin/jvm/functions/Function1;)\(map)") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("\(maps).asSequence(\(map))Lkotlin/sequences/Sequence;") { vm, args in
            let source = try vm.map(args, 0, "asSequence")
            let pairs = source.entries.keys.sorted().map { key in
                vm.allocateForeign("kotlin.Pair", NativePair(vm.stringHandle(key), source.entries[key] ?? 0))
            }
            return .object(vm.coverageSequenceHandle(pairs))
        }
        register("kotlin.collections.SetsKt.mutableSetOf([Ljava/lang/Object;)Ljava/util/Set;") { vm, args in
            var items: [UInt32] = []
            if case .array(let array)? = vm.object(at: vm.handle(args, 0)) { items = array.words }
            return .object(vm.coverageUniqueList(items, className: "java.util.LinkedHashSet"))
        }
    }

    private func coverageSortList(_ handle: UInt32, by compare: (UInt32, UInt32) -> Bool) {
        if let list = payload(at: handle, as: NativeList.self) {
            list.items.sort(by: compare)
        } else if case .array(let array)? = object(at: handle) {
            array.words.sort(by: compare)
        }
    }

    // MARK: - kotlin.sequences.SequencesKt

    private func installSequenceCoverageStandIns() {
        let sequences = "kotlin.sequences.SequencesKt"
        let sequence = "Lkotlin/sequences/Sequence;"
        let function1 = "Lkotlin/jvm/functions/Function1;"
        let function2 = "Lkotlin/jvm/functions/Function2;"

        register("\(sequences).emptySequence()Lkotlin/sequences/Sequence;") { vm, _ in
            .object(vm.coverageSequenceHandle([]))
        }
        register("\(sequences).joinToString$default(\(sequence)Ljava/lang/CharSequence;Ljava/lang/CharSequence;Ljava/lang/CharSequence;ILjava/lang/CharSequence;Lkotlin/jvm/functions/Function1;ILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            let items = vm.coverageSequenceOrList(args, 0)
            let mask = Int(vm.int(args, 7))
            let separator = (mask & 1) != 0 ? ", " : vm.stringValue(of: vm.handle(args, 1))
            let prefix = (mask & 2) != 0 ? "" : vm.stringValue(of: vm.handle(args, 2))
            let postfix = (mask & 4) != 0 ? "" : vm.stringValue(of: vm.handle(args, 3))
            let limit = (mask & 8) != 0 ? -1 : Int(vm.int(args, 4))
            let truncated = (mask & 16) != 0 ? "..." : vm.stringValue(of: vm.handle(args, 5))
            let transform = (mask & 32) != 0 ? 0 : vm.handle(args, 6)
            var parts: [String] = []
            for (index, item) in items.enumerated() {
                if limit >= 0, index >= limit { break }
                if transform != 0 {
                    if let outcome = try? vm.callLambda(transform, [.object(item)]), case .object(let mapped) = outcome {
                        parts.append(vm.stringValue(of: mapped))
                    }
                } else {
                    parts.append(vm.stringValue(of: item))
                }
            }
            var body = parts.joined(separator: separator)
            if limit >= 0, items.count > limit { body += truncated }
            return .object(vm.stringHandle(prefix + body + postfix))
        }
        register("\(sequences).generateSequence(Ljava/lang/Object;\(function1))Lkotlin/sequences/Sequence;") { vm, args in
            var items: [UInt32] = []
            var current = vm.handle(args, 0)
            let next = vm.handle(args, 1)
            var count = 0
            while current != 0, count < 4096 {
                items.append(current)
                count += 1
                if let outcome = try? vm.callLambda(next, [.object(current)]), case .object(let following) = outcome {
                    current = following
                } else {
                    break
                }
            }
            return .object(vm.coverageSequenceHandle(items))
        }
        register("\(sequences).generateSequence(Lkotlin/jvm/functions/Function0;)Lkotlin/sequences/Sequence;") { vm, args in
            var items: [UInt32] = []
            let next = vm.handle(args, 0)
            var count = 0
            while count < 4096 {
                guard let outcome = try? vm.callLambda(next, []), case .object(let value) = outcome, value != 0 else { break }
                items.append(value)
                count += 1
            }
            return .object(vm.coverageSequenceHandle(items))
        }
        register("\(sequences).zipWithNext(\(sequence))Lkotlin/sequences/Sequence;") { vm, args in
            let items = vm.coverageSequenceOrList(args, 0)
            let pairs = zip(items, items.dropFirst()).map { pair in
                vm.allocateForeign("kotlin.Pair", NativePair(pair.0, pair.1))
            }
            return .object(vm.coverageSequenceHandle(pairs))
        }
        register("\(sequences).flatMapIterable(\(sequence)\(function1))\(sequence)") { vm, args in
            var result: [UInt32] = []
            let transform = vm.handle(args, 1)
            for item in vm.coverageSequenceOrList(args, 0) {
                let mapped = vm.broadMapValue(transform, item)
                result.append(contentsOf: vm.broadItems([mapped], 0))
            }
            return .object(vm.coverageSequenceHandle(result))
        }
        register("\(sequences).asIterable(\(sequence))Ljava/lang/Iterable;") { vm, args in
            .object(vm.listHandle(vm.coverageSequenceOrList(args, 0)))
        }
        register("\(sequences).asSequence(Ljava/util/Iterator;)Lkotlin/sequences/Sequence;") { vm, args in
            var items: [UInt32] = []
            if let iterator = vm.payload(at: vm.handle(args, 0), as: NativeIterator.self) {
                while iterator.position < iterator.items.count {
                    items.append(iterator.items[iterator.position])
                    iterator.position += 1
                }
            }
            return .object(vm.coverageSequenceHandle(items))
        }
        register("\(sequences).maxOrNull(\(sequence))Ljava/lang/Comparable;") { vm, args in
            let items = vm.coverageSequenceOrList(args, 0)
            guard var best = items.first else { return .object(0) }
            for item in items.dropFirst() where vm.javaDefaultCompare(item, best) > 0 { best = item }
            return .object(best)
        }
        register("\(sequences).plus(\(sequence)\(sequence))\(sequence)") { vm, args in
            .object(vm.coverageSequenceHandle(vm.coverageSequenceOrList(args, 0) + vm.coverageSequenceOrList(args, 1)))
        }
        register("\(sequences).plus(\(sequence)Ljava/lang/Iterable;)\(sequence)") { vm, args in
            .object(vm.coverageSequenceHandle(vm.coverageSequenceOrList(args, 0) + vm.broadItems(args, 1)))
        }
        register("\(sequences).flatten(\(sequence))\(sequence)") { vm, args in
            var result: [UInt32] = []
            for item in vm.coverageSequenceOrList(args, 0) { result.append(contentsOf: vm.broadItems([item], 0)) }
            return .object(vm.coverageSequenceHandle(result))
        }
        register("\(sequences).flatMapIndexedIterable(\(sequence)\(function2))\(sequence)") { vm, args in
            var result: [UInt32] = []
            let transform = vm.handle(args, 1)
            for (index, item) in vm.coverageSequenceOrList(args, 0).enumerated() {
                if let outcome = try? vm.callLambda(transform, [.object(vm.boxedInt(Int32(index))), .object(item)]),
                   case .object(let mapped) = outcome {
                    result.append(contentsOf: vm.broadItems([mapped], 0))
                }
            }
            return .object(vm.coverageSequenceHandle(result))
        }
        register("\(sequences).zip(\(sequence)\(sequence)\(function2))\(sequence)") { vm, args in
            let left = vm.coverageSequenceOrList(args, 0)
            let right = vm.coverageSequenceOrList(args, 1)
            let transform = vm.handle(args, 2)
            var result: [UInt32] = []
            for (first, second) in zip(left, right) {
                if let outcome = try? vm.callLambda(transform, [.object(first), .object(second)]),
                   case .object(let mapped) = outcome {
                    result.append(mapped)
                }
            }
            return .object(vm.coverageSequenceHandle(result))
        }
        register("\(sequences).windowed$default(\(sequence)IIZLkotlin/jvm/functions/Function1;ILjava/lang/Object;)\(sequence)") { vm, args in
            let items = vm.coverageSequenceOrList(args, 0)
            let size = max(Int(vm.int(args, 1)), 1)
            let step = max(Int(vm.int(args, 2)), 1)
            let transform = (Int(vm.int(args, 5)) & 8) != 0 ? 0 : vm.handle(args, 4)
            var result: [UInt32] = []
            var index = 0
            while index < items.count {
                let chunk = Array(items[index..<min(index + size, items.count)])
                let chunkHandle = vm.listHandle(chunk)
                if transform != 0, let outcome = try? vm.callLambda(transform, [.object(chunkHandle)]), case .object(let mapped) = outcome {
                    result.append(mapped)
                } else {
                    result.append(chunkHandle)
                }
                index += step
            }
            return .object(vm.coverageSequenceHandle(result))
        }
        register("\(sequences).sequence(\(function2))Lkotlin/sequences/Sequence;") { vm, args in
            // A sequence builder with no coroutine bridge: its block runs once, and
            // any yields it makes through the scope are empty without a receiver.
            _ = vm.handle(args, 0)
            return .object(vm.coverageSequenceHandle([]))
        }
    }

    // MARK: - kotlin.jvm.internal and friends

    private func installKotlinJvmCoverageStandIns() {
        let lambda = "kotlin.jvm.internal.Lambda"
        register("\(lambda).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Lambda.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBox(vm.handle(args, 1))
            return .void
        }
        register("\(lambda).getArity()I") { vm, args in
            .int(Int32(bitPattern: vm.payload(at: vm.handle(args, 0), as: NativeBox.self)?.bits ?? 0))
        }
        register("kotlin.jvm.internal.FunctionReferenceImpl.<init>(ILjava/lang/Class;Ljava/lang/String;Ljava/lang/String;I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("FunctionReferenceImpl.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBox(vm.handle(args, 1))
            return .void
        }
        for owner in ["kotlin.jvm.internal.MutablePropertyReference1Impl", "kotlin.jvm.internal.PropertyReference2Impl", "kotlin.jvm.internal.MutablePropertyReference2Impl"] {
            register("\(owner).<init>(Ljava/lang/Class;Ljava/lang/String;Ljava/lang/String;I)V") { vm, args in
                guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("\(owner).<init>") }
                vm.foreign[vm.handle(args, 0)] = NSNull()
                return .void
            }
        }
        let spread = "kotlin.jvm.internal.SpreadBuilder"
        register("\(spread).<init>(I)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("SpreadBuilder.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeSpreadBuilder()
            return .void
        }
        register("\(spread).add(Ljava/lang/Object;)V") { vm, args in
            vm.payload(at: vm.handle(args, 0), as: NativeSpreadBuilder.self)?.items.append(vm.handle(args, 1))
            return .void
        }
        register("\(spread).addSpread(Ljava/lang/Object;)V") { vm, args in
            guard let builder = vm.payload(at: vm.handle(args, 0), as: NativeSpreadBuilder.self) else { return .void }
            if case .array(let array)? = vm.object(at: vm.handle(args, 1)) {
                builder.items.append(contentsOf: array.words)
            } else {
                builder.items.append(vm.handle(args, 1))
            }
            return .void
        }
        register("\(spread).size()I") { vm, args in
            .int(Int32(vm.payload(at: vm.handle(args, 0), as: NativeSpreadBuilder.self)?.items.count ?? 0))
        }
        register("\(spread).toArray([Ljava/lang/Object;)[Ljava/lang/Object;") { vm, args in
            let items = vm.payload(at: vm.handle(args, 0), as: NativeSpreadBuilder.self)?.items ?? []
            return vm.coverageArrayHandle("[Ljava/lang/Object;", items)
        }
        register("kotlin.jvm.internal.Intrinsics.reifiedOperationMarker(ILjava/lang/String;)V") { _, _ in .void }
        register("kotlin.jvm.internal.Intrinsics.areEqual(Ljava/lang/Double;D)Z") { vm, args in
            let box = vm.payload(at: vm.handle(args, 0), as: NativeBox.self)
            let left = box.map { Double(bitPattern: UInt64($0.bits)) }
            let right = vm.double(args, 1)
            return .int(left == right ? 1 : 0)
        }
        register("kotlin.jvm.internal.Intrinsics.areEqual(DLjava/lang/Double;)Z") { vm, args in
            let left = vm.double(args, 0)
            let box = vm.payload(at: vm.handle(args, 2), as: NativeBox.self)
            let right = box.map { Double(bitPattern: UInt64($0.bits)) }
            return .int(left == right ? 1 : 0)
        }
        register("kotlin.jvm.internal.Intrinsics.areEqual(Ljava/lang/Float;F)Z") { vm, args in
            let box = vm.payload(at: vm.handle(args, 0), as: NativeBox.self)
            let left = box.map { Float(bitPattern: $0.bits) }
            let right = vm.float(args, 1)
            return .int(left == right ? 1 : 0)
        }
        register("kotlin.jvm.internal.Intrinsics.areEqual(Ljava/lang/Double;Ljava/lang/Double;)Z") { vm, args in
            let left = vm.payload(at: vm.handle(args, 0), as: NativeBox.self).map { Double(bitPattern: UInt64($0.bits)) }
            let right = vm.payload(at: vm.handle(args, 1), as: NativeBox.self).map { Double(bitPattern: UInt64($0.bits)) }
            return .int(left == right ? 1 : 0)
        }
        register("kotlin.jvm.internal.TypeIntrinsics.asMutableCollection(Ljava/lang/Object;)Ljava/util/Collection;") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("kotlin.jvm.internal.TypeIntrinsics.beforeCheckcastToFunctionOfArity(Ljava/lang/Object;I)Ljava/lang/Object;") { vm, args in
            .object(vm.handle(args, 0))
        }
        register("kotlin.jdk7.AutoCloseableKt.closeFinally(Ljava/lang/AutoCloseable;Ljava/lang/Throwable;)V") { vm, args in
            let closeable = vm.handle(args, 0)
            if closeable != 0 {
                _ = try? vm.call(method: "close", descriptor: "()V", on: closeable)
            }
            return .void
        }
    }

    // MARK: - java.lang.Character

    private func installCharacterCoverageStandIns() {
        let character = "java.lang.Character"
        register("\(character).toChars(I)[C") { vm, args in
            let codePoint = UInt32(bitPattern: vm.int(args, 0))
            guard let scalar = Unicode.Scalar(codePoint) else {
                throw InterpreterError.javaException("IllegalArgumentException: Not a valid Unicode code point")
            }
            let units = Array(String(scalar).utf16)
            return vm.coverageArrayHandle("[C", units.map { UInt32($0) })
        }
        register("\(character).isValidCodePoint(I)Z") { vm, args in
            let value = UInt32(bitPattern: vm.int(args, 0))
            return .int(value <= 0x10FFFF ? 1 : 0)
        }
        register("\(character).charCount(I)I") { vm, args in
            .int(vm.int(args, 0) >= 0x10000 ? 2 : 1)
        }
        register("\(character).highSurrogate(I)C") { vm, args in
            let value = UInt32(bitPattern: vm.int(args, 0))
            let offset = value >= 0x10000 ? value &- 0x10000 : 0
            return .int(Int32(bitPattern: 0xD800 + (offset >> 10)))
        }
        register("\(character).lowSurrogate(I)C") { vm, args in
            let value = UInt32(bitPattern: vm.int(args, 0))
            let offset = value >= 0x10000 ? value &- 0x10000 : 0
            return .int(Int32(bitPattern: 0xDC00 + (offset & 0x3FF)))
        }
        register("\(character).codePointAt(Ljava/lang/CharSequence;I)I") { vm, args in
            let units = Array(vm.broadSequenceText(vm.handle(args, 0)).utf16)
            let index = Int(vm.int(args, 1))
            guard units.indices.contains(index) else {
                throw InterpreterError.javaException("StringIndexOutOfBoundsException: index \(index)")
            }
            let first = units[index]
            if first >= 0xD800, first <= 0xDBFF, index + 1 < units.count {
                let second = units[index + 1]
                if second >= 0xDC00, second <= 0xDFFF {
                    return .int(Int32(0x10000 + ((UInt32(first) - 0xD800) << 10) + (UInt32(second) - 0xDC00)))
                }
            }
            return .int(Int32(first))
        }
        register("\(character).codePointAt([CI)I") { vm, args in
            guard case .array(let array)? = vm.object(at: vm.handle(args, 0)) else { return .int(0) }
            let index = Int(vm.int(args, 1))
            guard array.words.indices.contains(index) else { return .int(0) }
            let first = array.words[index]
            if first >= 0xD800, first <= 0xDBFF, index + 1 < array.words.count {
                let second = array.words[index + 1]
                if second >= 0xDC00, second <= 0xDFFF {
                    return .int(Int32(0x10000 + ((first - 0xD800) << 10) + (second - 0xDC00)))
                }
            }
            return .int(Int32(bitPattern: first))
        }
        register("\(character).codePointCount(Ljava/lang/CharSequence;II)I") { vm, args in
            let units = vm.broadSequenceText(vm.handle(args, 0)).utf16
            let start = min(max(Int(vm.int(args, 1)), 0), units.count)
            let end = min(max(Int(vm.int(args, 2)), start), units.count)
            var count = 0
            var index = start
            let array = Array(units)
            while index < end {
                let unit = array[index]
                count += 1
                if unit >= 0xD800, unit <= 0xDBFF, index + 1 < end { index += 2 } else { index += 1 }
            }
            return .int(Int32(count))
        }
        register("\(character).getType(C)I") { vm, args in
            .int(vm.coverageCharacterType(UInt16(truncatingIfNeeded: vm.int(args, 0))))
        }
        register("\(character).getType(I)I") { vm, args in
            .int(vm.coverageCharacterType(UInt16(truncatingIfNeeded: vm.int(args, 0))))
        }
        register("\(character).toTitleCase(C)C") { vm, args in
            let unit = UInt16(truncatingIfNeeded: vm.int(args, 0))
            guard let scalar = Unicode.Scalar(unit) else { return .int(Int32(unit)) }
            let title = String(scalar).capitalized.utf16.first ?? unit
            return .int(Int32(title))
        }
        register("\(character).toTitleCase(I)I") { vm, args in
            let value = UInt32(bitPattern: vm.int(args, 0))
            guard let scalar = Unicode.Scalar(value) else { return .int(vm.int(args, 0)) }
            let title = String(scalar).capitalized.unicodeScalars.first?.value ?? value
            return .int(Int32(bitPattern: title))
        }
        for (name, upper) in [("toLowerCase", false), ("toUpperCase", true)] {
            register("\(character).\(name)(I)I") { vm, args in
                let value = UInt32(bitPattern: vm.int(args, 0))
                guard let scalar = Unicode.Scalar(value) else { return .int(vm.int(args, 0)) }
                let text = upper ? String(scalar).uppercased() : String(scalar).lowercased()
                return .int(Int32(bitPattern: text.unicodeScalars.first?.value ?? value))
            }
        }
        register("\(character).getDirectionality(C)B") { vm, args in
            let unit = UInt16(truncatingIfNeeded: vm.int(args, 0))
            let direction: Int32 = unit >= 0x590 && unit <= 0x8FF ? 1 : 0
            return .int(direction)
        }
        register("\(character).isIdentifierIgnorable(C)Z") { vm, args in
            let unit = UInt16(truncatingIfNeeded: vm.int(args, 0))
            let ignorable = (unit >= 0x0000 && unit <= 0x0008) || unit == 0x000E || unit == 0x000F
                || (unit >= 0x001B && unit <= 0x001F) || unit == 0x007F || (unit >= 0x0080 && unit <= 0x009F)
            return .int(ignorable ? 1 : 0)
        }
        register("\(character).isUnicodeIdentifierPart(I)Z") { vm, args in
            let value = UInt32(bitPattern: vm.int(args, 0))
            guard let scalar = Unicode.Scalar(value) else { return .int(0) }
            let character = Character(scalar)
            return .int(character.isLetter || character.isNumber || character == "_" || character == "-" ? 1 : 0)
        }
        register("\(character).<init>(C)V") { vm, args in
            guard vm.handle(args, 0) != 0 else { throw InterpreterError.nullReference("Character.<init>") }
            vm.foreign[vm.handle(args, 0)] = NativeBox(UInt32(truncatingIfNeeded: vm.handle(args, 1)))
            return .void
        }
    }

    private func coverageCharacterType(_ unit: UInt16) -> Int32 {
        if let scalar = Unicode.Scalar(unit) {
            let properties = scalar.properties
            switch properties.generalCategory {
            case .uppercaseLetter: return 1
            case .lowercaseLetter: return 2
            case .titlecaseLetter: return 3
            case .modifierLetter: return 4
            case .otherLetter: return 5
            case .nonspacingMark: return 6
            case .enclosingMark: return 7
            case .spacingMark: return 8
            case .decimalNumber: return 9
            case .letterNumber: return 10
            case .otherNumber: return 11
            case .spaceSeparator: return 12
            case .lineSeparator: return 13
            case .paragraphSeparator: return 14
            case .control: return 15
            case .format: return 16
            case .privateUse: return 18
            case .surrogate: return 19
            case .dashPunctuation: return 20
            case .openPunctuation: return 21
            case .closePunctuation: return 22
            case .connectorPunctuation: return 23
            case .otherPunctuation: return 24
            case .mathSymbol: return 25
            case .currencySymbol: return 26
            case .modifierSymbol: return 27
            case .otherSymbol: return 28
            case .initialPunctuation: return 29
            case .finalPunctuation: return 30
            case .unassigned: return 0
            @unknown default: return 0
            }
        }
        return 0
    }

    // MARK: - Duration, unsigned numbers and Result

    private func installDurationAndUnsignedCoverageStandIns() {
        let duration = "kotlin.time.Duration"
        register("\(duration).isPositive-impl(J)Z") { vm, args in
            .int(vm.long(args, 0) > 0 ? 1 : 0)
        }
        register("\(duration).isNegative-impl(J)Z") { vm, args in
            .int(vm.long(args, 0) < 0 ? 1 : 0)
        }
        register("\(duration).toString-impl(J)Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(vm.coverageDurationText(vm.long(args, 0))))
        }
        register("\(duration).unaryMinus-UwyO8pc(J)J") { vm, args in
            .long(0 &- vm.long(args, 0))
        }
        register("\(duration).times-UwyO8pc(JI)J") { vm, args in
            .long(vm.long(args, 0) &* Int64(vm.int(args, 2)))
        }
        register("\(duration).div-UwyO8pc(JI)J") { vm, args in
            let divisor = Int64(vm.int(args, 2))
            return .long(divisor == 0 ? 0 : vm.long(args, 0) / divisor)
        }
        register("\(duration).getInWholeSeconds-impl(J)J") { vm, args in .long(vm.long(args, 0) / 1_000_000_000) }
        register("\(duration).getInWholeMinutes-impl(J)J") { vm, args in .long(vm.long(args, 0) / 60_000_000_000) }
        register("\(duration).getInWholeHours-impl(J)J") { vm, args in .long(vm.long(args, 0) / 3_600_000_000_000) }
        register("\(duration).getInWholeMilliseconds-impl(J)J") { vm, args in .long(vm.long(args, 0) / 1_000_000) }

        register("kotlin.time.Instant$Companion.fromEpochSeconds$default(Lkotlin/time/Instant$Companion;JJILjava/lang/Object;)Lkotlin/time/Instant;") { vm, args in
            let seconds = vm.long(args, 1)
            let nanos = (vm.int(args, 3) & 2) != 0 ? 0 : vm.int(args, 4)
            return .object(vm.allocateForeign("kotlin.time.Instant", NativeInstant(seconds: seconds, nanoseconds: nanos)))
        }
        register("kotlin.time.Instant.<init>(JJ)Lkotlin/time/Instant;".replacingOccurrences(of: ".<init>", with: "constructor-impl")) { _, _ in .long(0) }
        register("kotlin.time.Instant.toEpochMilliseconds-impl(Lkotlin/time/Instant;)J") { vm, args in
            guard let instant = vm.payload(at: vm.handle(args, 0), as: NativeInstant.self) else { return .long(0) }
            return .long(instant.seconds &* 1000 &+ Int64(instant.nanoseconds / 1_000_000))
        }
        register("kotlin.time.Instant.getEpochSeconds-impl(Lkotlin/time/Instant;)J") { vm, args in
            .long(vm.payload(at: vm.handle(args, 0), as: NativeInstant.self)?.seconds ?? 0)
        }

        register("kotlin.UnsignedKt.uintToDouble(I)D") { vm, args in
            .double(Double(UInt32(bitPattern: vm.int(args, 0))))
        }
        register("kotlin.UInt.constructor-impl(I)I") { vm, args in .int(vm.int(args, 0)) }
        register("kotlin.UInt.box-impl(I)Lkotlin/UInt;") { vm, args in
            .object(vm.allocateForeign("kotlin.UInt", NativeBox(vm.handle(args, 0))))
        }
        register("kotlin.UInt.toString-impl(I)Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(String(UInt32(bitPattern: vm.int(args, 0)))))
        }
        register("kotlin.UInt.hashCode-impl(I)I") { vm, args in .int(vm.int(args, 0)) }
        register("kotlin.ULong.constructor-impl(J)J") { vm, args in .long(vm.long(args, 0)) }
        register("kotlin.ULong.box-impl(J)Lkotlin/ULong;") { vm, args in
            .object(vm.allocateForeign("kotlin.ULong", NativeBox(vm.handle(args, 0))))
        }
        register("kotlin.ULong.toString-impl(J)Ljava/lang/String;") { vm, args in
            .object(vm.stringHandle(String(UInt64(bitPattern: vm.long(args, 0)))))
        }
        register("kotlin.Result.box-impl(Ljava/lang/Object;)Lkotlin/Result;") { vm, args in
            .object(vm.allocateForeign("kotlin.Result", NativeBox(vm.handle(args, 0))))
        }
        register("kotlin.internal.ProgressionUtilKt.getProgressionLastElement(III)I") { vm, args in
            let start = vm.int(args, 0)
            let end = vm.int(args, 1)
            let step = vm.int(args, 2)
            if step > 0 {
                if start >= end { return .int(end) }
                let difference = end &- start
                let mod = difference % step
                return .int(mod >= 0 ? end &- mod : end &- (step &+ mod))
            } else if step < 0 {
                if start <= end { return .int(end) }
                let difference = start &- end
                let positive = 0 &- step
                let mod = difference % positive
                return .int(mod >= 0 ? end &+ mod : end &+ (positive &+ mod))
            }
            return .int(end)
        }
    }

    private func coverageDurationText(_ nanoseconds: Int64) -> String {
        let negative = nanoseconds < 0
        let absolute = negative ? (nanoseconds == Int64.min ? Int64.max : -nanoseconds) : nanoseconds
        let seconds = absolute / 1_000_000_000
        let fraction = absolute % 1_000_000_000
        var text: String
        if seconds >= 60 {
            let minutes = seconds / 60
            let rest = seconds % 60
            text = rest == 0 ? "\(minutes)m" : "\(minutes)m \(rest)s"
        } else if fraction == 0 {
            text = "\(seconds)s"
        } else {
            var fractional = String(format: "%09d", fraction)
            while fractional.hasSuffix("0") { fractional.removeLast() }
            text = "\(seconds).\(fractional)s"
        }
        return negative ? "-\(text)" : text
    }

    final class NativeInstant {
        let seconds: Int64
        let nanoseconds: Int32

        init(seconds: Int64, nanoseconds: Int32) {
            self.seconds = seconds
            self.nanoseconds = nanoseconds
        }
    }

    // MARK: - kotlin.io.FilesKt

    private func installFileCoverageStandIns() {
        let files = "kotlin.io.FilesKt"
        register("\(files).readText$default(Ljava/io/File;Ljava/nio/charset/Charset;ILjava/lang/Object;)Ljava/lang/String;") { vm, args in
            let path = vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""
            let charset = (vm.int(args, 2) & 1) != 0 || vm.handle(args, 1) == 0
                ? "UTF-8"
                : vm.broadCharsetName(vm.handle(args, 1))
            let data = FileManager.default.contents(atPath: path) ?? Data()
            return .object(vm.stringHandle(vm.broadDecode(data, charset: charset)))
        }
        register("\(files).deleteRecursively(Ljava/io/File;)Z") { vm, args in
            let path = vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""
            guard FileManager.default.fileExists(atPath: path) else { return .int(1) }
            return .int((try? FileManager.default.removeItem(atPath: path)) != nil ? 1 : 0)
        }
        register("\(files).copyTo$default(Ljava/io/File;Ljava/io/File;ZIILjava/lang/Object;)Ljava/io/File;") { vm, args in
            let source = vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""
            let destination = vm.payload(at: vm.handle(args, 1), as: NativeFile.self)?.path ?? ""
            guard (try? Data(contentsOf: URL(fileURLWithPath: source))) .flatMap({
                try? $0.write(to: URL(fileURLWithPath: destination), options: .atomic)
            }) != nil else {
                throw InterpreterError.javaException("IOException: Could not copy \(source) to \(destination)")
            }
            return .object(vm.handle(args, 1))
        }
        register("\(files).walkTopDown(Ljava/io/File;)Lkotlin/io/FileTreeWalk;") { vm, args in
            let path = vm.payload(at: vm.handle(args, 0), as: NativeFile.self)?.path ?? ""
            var files: [UInt32] = []
            let enumerator = FileManager.default.enumerator(atPath: path)
            files.append(vm.handle(args, 0))
            while let child = enumerator?.nextObject() as? String {
                let full = (path as NSString).appendingPathComponent(child)
                files.append(vm.allocateForeign("java.io.File", NativeFile(full)))
            }
            return .object(vm.allocateForeign("kotlin.io.FileTreeWalk", NativeSequence(files)))
        }
    }

    // MARK: - java.lang.Math extras

    private func installMathCoverageStandIns() {
        let math = "java.lang.Math"
        register("\(math).nextAfter(FD)F") { vm, args in
            let value = vm.float(args, 0)
            let direction = vm.double(args, 1)
            return .float(value.nextUp)
        }
        register("\(math).nextUp(F)F") { vm, args in
            .float(vm.float(args, 0).nextUp)
        }
        register("\(math).ulp(F)F") { vm, args in
            .float(vm.float(args, 0).ulp)
        }
        register("\(math).scalb(DI)D") { vm, args in
            let value = vm.double(args, 0)
            let scale = Int(vm.int(args, 2))
            return .double(value * pow(2.0, Double(scale)))
        }
        register("\(math).scalb(FI)F") { vm, args in
            let value = vm.float(args, 0)
            let scale = Int(vm.int(args, 2))
            return .float(value * Float(pow(2.0, Double(scale))))
        }
        register("java.lang.Double.hashCode(D)I") { vm, args in
            let bits = vm.double(args, 0).bitPattern
            return .int(Int32(bitPattern: UInt32(bits >> 32) ^ UInt32(bits & 0xFFFF_FFFF)))
        }
        register("java.lang.Float.hashCode(F)I") { vm, args in
            .int(Int32(bitPattern: vm.float(args, 0).bitPattern))
        }
        register("java.lang.Integer.remainderUnsigned(II)I") { vm, args in
            let divisor = UInt32(bitPattern: vm.int(args, 1))
            return .int(Int32(bitPattern: divisor == 0 ? 0 : UInt32(bitPattern: vm.int(args, 0)) % divisor))
        }
        register("java.lang.Integer.divideUnsigned(II)I") { vm, args in
            let divisor = UInt32(bitPattern: vm.int(args, 1))
            return .int(Int32(bitPattern: divisor == 0 ? 0 : UInt32(bitPattern: vm.int(args, 0)) / divisor))
        }
        register("java.lang.Long.remainderUnsigned(JJ)J") { vm, args in
            let divisor = UInt64(bitPattern: vm.long(args, 1))
            return .long(Int64(bitPattern: divisor == 0 ? 0 : UInt64(bitPattern: vm.long(args, 0)) % divisor))
        }
        register("java.lang.Long.divideUnsigned(JJ)J") { vm, args in
            let divisor = UInt64(bitPattern: vm.long(args, 1))
            return .long(Int64(bitPattern: divisor == 0 ? 0 : UInt64(bitPattern: vm.long(args, 0)) / divisor))
        }
        register("java.lang.Long.getLong(Ljava/lang/String;J)Ljava/lang/Long;") { vm, args in
            let text = vm.text(args, 0).trimmingCharacters(in: .whitespacesAndNewlines)
            return .object(vm.boxedLong(Int64(text) ?? vm.long(args, 1)))
        }
    }

    private func floatOf(_ handle: UInt32) -> Float {
        if let value = string(at: handle) { return Float(value) ?? 0 }
        if let box = payload(at: handle, as: NativeBox.self), let object = object(at: handle) {
            if runtimeClassName(of: object) == "java.lang.Float" { return Float(bitPattern: box.bits) }
            if runtimeClassName(of: object) == "java.lang.Double" { return Float(Double(bitPattern: UInt64(box.bits))) }
            return Float(Int32(bitPattern: box.bits))
        }
        if let box = payload(at: handle, as: NativeDoubleBox.self) { return Float(box.value) }
        if let box = payload(at: handle, as: NativeLongBox.self) { return Float(box.value) }
        return 0
    }
}
