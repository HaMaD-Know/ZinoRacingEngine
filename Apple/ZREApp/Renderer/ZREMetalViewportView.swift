import MetalKit
import SwiftUI
import UIKit

struct ZREMetalViewportView: UIViewRepresentable {
    @ObservedObject var store: EditorStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.isMultipleTouchEnabled = true
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = false

        if let renderer = ZREMetalRenderer(mtkView: mtkView, store: store) {
            context.coordinator.renderer = renderer
            mtkView.delegate = renderer
            store.renderer = renderer
        }

        // Gestures for touch, Apple Pencil, mouse, and trackpad
        let singleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.onSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.onDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        singleTap.require(toFail: doubleTap)

        let oneFingerPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.onOneFingerPan(_:)))
        oneFingerPan.minimumNumberOfTouches = 1
        oneFingerPan.maximumNumberOfTouches = 1

        let twoFingerPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.onTwoFingerPan(_:)))
        twoFingerPan.minimumNumberOfTouches = 2
        twoFingerPan.maximumNumberOfTouches = 2
        twoFingerPan.allowedScrollTypesMask = .all

        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.onPinch(_:)))

        mtkView.addGestureRecognizer(singleTap)
        mtkView.addGestureRecognizer(doubleTap)
        mtkView.addGestureRecognizer(oneFingerPan)
        mtkView.addGestureRecognizer(twoFingerPan)
        mtkView.addGestureRecognizer(pinch)

        return mtkView
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject {
        let store: EditorStore
        var renderer: ZREMetalRenderer?
        private var lastPinchScale: CGFloat = 1.0
        private var lastTwoFingerTrans: CGPoint = .zero

        init(store: EditorStore) {
            self.store = store
        }

        @objc func onSingleTap(_ g: UITapGestureRecognizer) {
            guard g.state == .ended, let v = g.view else { return }
            renderer?.handleTap(at: g.location(in: v))
        }

        @objc func onDoubleTap(_ g: UITapGestureRecognizer) {
            guard g.state == .ended, let v = g.view else { return }
            renderer?.handleDoubleTap(at: g.location(in: v))
        }

        @objc func onOneFingerPan(_ g: UIPanGestureRecognizer) {
            guard let v = g.view, let renderer else { return }
            let loc = g.location(in: v)
            switch g.state {
            case .began:
                _ = renderer.beginDrag(at: loc)
            case .changed:
                renderer.updateDrag(at: loc)
            case .ended, .cancelled:
                renderer.endDrag()
            default:
                break
            }
        }

        @objc func onTwoFingerPan(_ g: UIPanGestureRecognizer) {
            guard let v = g.view, let renderer else { return }
            let t = g.translation(in: v)
            if g.state == .began {
                lastTwoFingerTrans = t
            } else if g.state == .changed {
                let dx = Float(t.x - lastTwoFingerTrans.x)
                let dy = Float(t.y - lastTwoFingerTrans.y)
                lastTwoFingerTrans = t
                renderer.panCamera(dx: dx, dy: dy)
            }
        }

        @objc func onPinch(_ g: UIPinchGestureRecognizer) {
            guard let renderer else { return }
            if g.state == .began {
                lastPinchScale = g.scale
            } else if g.state == .changed {
                let delta = Float(g.scale / max(lastPinchScale, 0.01))
                lastPinchScale = g.scale
                renderer.zoomCamera(scaleFactor: delta)
            }
        }
    }
}
