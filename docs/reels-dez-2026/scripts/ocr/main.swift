// ocr <pasta_frames> <termos separados por |>  → JSON {frame: [[x,y,w,h] normalizados, origem topo-esq]}
import Foundation
import Vision
import AppKit
let args = CommandLine.arguments
let dir = args[1]
let termos = args[2].lowercased().split(separator: "|").map { String($0) }
let fm = FileManager.default
let files = try! fm.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".png") }.sorted()
var out: [String: [[Double]]] = [:]
for f in files {
    guard let img = NSImage(contentsOfFile: dir + "/" + f),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    req.recognitionLanguages = ["pt-BR"]
    req.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: cg).perform([req])
    var boxes: [[Double]] = []
    for obs in req.results ?? [] {
        guard let cand = obs.topCandidates(1).first else { continue }
        let s = cand.string.lowercased()
        if termos.contains(where: { s.contains($0) }) {
            let b = obs.boundingBox
            boxes.append([b.minX, 1 - b.maxY, b.width, b.height])
        }
    }
    if !boxes.isEmpty { out[f] = boxes }
}
let data = try! JSONSerialization.data(withJSONObject: out)
print(String(data: data, encoding: .utf8)!)
