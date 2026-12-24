import Darwin

/// A growing list for building the scene at launch. Memory from an ordinary array that size stays with the app after it is
/// freed, over 100 MB of it; these pages go straight back to macOS. Untouched capacity costs nothing.
final class Pages<T> {
    let base: UnsafeMutablePointer<T>
    var count = 0
    private let capacity: Int, bytes: Int

    init(capacity: Int) {
        self.capacity = capacity
        bytes = max(capacity * MemoryLayout<T>.stride, 1)
        let p = mmap(nil, bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0)
        guard let p, p != MAP_FAILED else { fatalError("out of memory") }
        base = p.bindMemory(to: T.self, capacity: capacity)
    }
    deinit { munmap(base, bytes) }

    @inline(__always) func append(_ v: T) {
        precondition(count < capacity)
        base[count] = v; count += 1
    }

    @inline(__always) subscript(_ i: Int) -> T { base[i] }
}
