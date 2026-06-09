import Foundation
import CoreGraphics
import CoreImage
import SwiftUI

class WorkoutViewModel: ObservableObject {
    @Published var currentFrame: CGImage?
    @Published var currentPose: BodyPose?
    
    let cameraManager = CameraManager()
    let poseEstimator = PoseEstimator()
    @ObservedObject var workoutEngine = WorkoutEngine()
    private let speechSynthesizer = SpeechSynthesizer()
    
    private let context = CIContext()
    
    init() {
        cameraManager.delegate = self
        poseEstimator.delegate = self
        
        // Conectar el motor de ejercicio con el sintetizador de voz
        workoutEngine.onFeedbackTriggered = { [weak self] message in
            self?.speechSynthesizer.speak(message)
        }
    }
    
    func startSession() {
        workoutEngine.resetSession()
        cameraManager.startSession()
    }
    
    func stopSession() {
        cameraManager.stopSession()
    }
    
    private func convertToCGImage(_ pixelBuffer: CVPixelBuffer) -> CGImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        return context.createCGImage(ciImage, from: ciImage.extent)
    }
}

extension WorkoutViewModel: CameraManagerDelegate {
    func cameraManager(_ manager: CameraManager, didOutput pixelBuffer: CVPixelBuffer) {
        // 1. Procesar pose asíncronamente
        poseEstimator.processFrame(pixelBuffer)
        
        // 2. Convertir el frame para dibujarlo en la pantalla
        if let cgImage = convertToCGImage(pixelBuffer) {
            DispatchQueue.main.async {
                self.currentFrame = cgImage
            }
        }
    }
}

extension WorkoutViewModel: PoseEstimatorDelegate {
    func poseEstimator(_ estimator: PoseEstimator, didDetectPose pose: BodyPose) {
        self.currentPose = pose
        self.workoutEngine.processPose(pose)
    }
}
