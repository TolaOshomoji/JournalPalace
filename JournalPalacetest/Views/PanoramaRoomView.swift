// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// PanoramaRoomView.swift
// Takes an image and maps it onto the inside of a 3D sphere using SceneKit.
// The camera sits at the center so when you drag around it feels like
// you're actually standing inside the room looking around.

import SwiftUI
import SceneKit

// MARK: - SwiftUI wrapper view (presented as fullScreenCover)

struct PanoramaRoomView: View {
    let roomTitle: String
    let roomColor: Color
    let image: UIImage

    @Environment(\.dismiss) private var dismiss
    @State private var showHint = true

    var body: some View {
        ZStack {
            // 3D scene fills the whole screen
            PanoramaSceneView(image: image)
                .ignoresSafeArea()

            // Hint overlay — fades out after 2 seconds
            if showHint {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "hand.draw.fill")
                            .font(.title3)
                        Text("Drag to look around")
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 60)
                }
                .transition(.opacity)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        withAnimation(.easeOut(duration: 0.8)) {
                            showHint = false
                        }
                    }
                }
            }

            // Top bar — room title + close button
            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(roomTitle)
                            .font(.system(size: 18, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                        Text("360° View")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.6))
                            .tracking(1.5)
                    }
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white, .black.opacity(0.5))
                            .symbolRenderingMode(.palette)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 60)
                .padding(.bottom, 16)
                .background(
                    LinearGradient(
                        colors: [.black.opacity(0.7), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                )
                Spacer()
            }
        }
        .statusBar(hidden: true)
    }
}

// MARK: - SceneKit renderer (UIViewRepresentable)

struct PanoramaSceneView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView(frame: .zero)
        scnView.scene = makePanoramaScene()
        scnView.backgroundColor = .black
        scnView.antialiasingMode = .multisampling4X

        // Allow free drag-to-look-around gesture
        scnView.allowsCameraControl = true
        scnView.defaultCameraController.interactionMode = .orbitTurntable
        scnView.defaultCameraController.inertiaEnabled = true
        scnView.defaultCameraController.inertiaFriction = 0.07  // smooth deceleration

        // Prevent pinch-zoom from going too far in or out
        scnView.defaultCameraController.minimumVerticalAngle = -85
        scnView.defaultCameraController.maximumVerticalAngle = 85

        return scnView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    private func makePanoramaScene() -> SCNScene {
        let scene = SCNScene()

        // --- Panorama sphere ---
        // Large sphere — we sit at the centre and look outward at the inner surface
        let sphere = SCNSphere(radius: 10.0)
        sphere.segmentCount = 128      // more segments = smoother image mapping

        let material = SCNMaterial()
        material.diffuse.contents = image
        material.isDoubleSided = true
        material.cullMode = .front     // render the INSIDE face only
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        sphere.materials = [material]

        let sphereNode = SCNNode(geometry: sphere)
        scene.rootNode.addChildNode(sphereNode)

        // --- Camera at centre of sphere ---
        let cameraNode = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 120       // wider FOV — less zoomed in, more of the scene visible
        camera.zNear = 0.1
        camera.zFar = 20
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        // --- Ambient light so the texture isn't washed out ---
        let ambientLight = SCNNode()
        ambientLight.light = SCNLight()
        ambientLight.light?.type = .ambient
        ambientLight.light?.intensity = 1000
        ambientLight.light?.color = UIColor.white
        scene.rootNode.addChildNode(ambientLight)

        return scene
    }
}

// MARK: - Preview

#Preview {
    PanoramaRoomView(
        roomTitle: "Happiness Room",
        roomColor: .yellow,
        image: UIImage(systemName: "photo")!
    )
}
