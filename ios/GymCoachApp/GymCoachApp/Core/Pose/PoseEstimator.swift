import Foundation
import Vision
import CoreGraphics

struct PoseKeypoint {
    let position: CGPoint  // Normalizado [0.0, 1.0], donde (0,0) es abajo-izquierda en Vision
    let confidence: Float
}

struct BodyPose {
    var nose: PoseKeypoint?
    var neck: PoseKeypoint?
    
    var leftShoulder: PoseKeypoint?
    var rightShoulder: PoseKeypoint?
    var leftElbow: PoseKeypoint?
    var rightElbow: PoseKeypoint?
    var leftWrist: PoseKeypoint?
    var rightWrist: PoseKeypoint?
    
    var leftHip: PoseKeypoint?
    var rightHip: PoseKeypoint?
    var leftKnee: PoseKeypoint?
    var rightKnee: PoseKeypoint?
    var leftAnkle: PoseKeypoint?
    var rightAnkle: PoseKeypoint?
}

protocol PoseEstimatorDelegate: AnyObject {
    func poseEstimator(_ estimator: PoseEstimator, didDetectPose pose: BodyPose)
}

class PoseEstimator {
    weak var delegate: PoseEstimatorDelegate?
    
    private let sequenceHandler = VNImageRequestHandler(cvPixelBuffer: CVPixelBufferCreate(nil, 0, 0, 0, nil)!, options: [:]) // Placeholder initialized
    
    func processFrame(_ pixelBuffer: CVPixelBuffer) {
        let request = VNDetectHumanBodyPoseRequest { [weak self] request, error in
            guard let self = self else { return }
            if let error = error {
                print("Error en detección de pose: \(error.localizedDescription)")
                return
            }
            
            guard let observations = request.results as? [VNRecognizedPointsObservation],
                  let observation = observations.first else {
                return
            }
            
            let pose = self.extractKeypoints(from: observation)
            DispatchQueue.main.async {
                self.delegate?.poseEstimator(self, didDetectPose: pose)
            }
        }
        
        // Ejecutar la petición
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            print("Fallo al realizar la petición de Vision: \(error)")
        }
    }
    
    private func extractKeypoints(from observation: VNRecognizedPointsObservation) -> BodyPose {
        var pose = BodyPose()
        
        let jointKeys: [VNRecognizedPointsObservation.JointName: (inout BodyPose, (inout BodyPose, PoseKeypoint) -> Void)] = [
            .nose: (&pose, { $0.nose = $1 }),
            .neck: (&pose, { $0.neck = $1 }),
            .leftShoulder: (&pose, { $0.leftShoulder = $1 }),
            .rightShoulder: (&pose, { $0.rightShoulder = $1 }),
            .leftElbow: (&pose, { $0.leftElbow = $1 }),
            .rightElbow: (&pose, { $0.rightElbow = $1 }),
            .leftWrist: (&pose, { $0.leftWrist = $1 }),
            .rightWrist: (&pose, { $0.rightWrist = $1 }),
            .leftHip: (&pose, { $0.leftHip = $1 }),
            .rightHip: (&pose, { $0.rightHip = $1 }),
            .leftKnee: (&pose, { $0.leftKnee = $1 }),
            .rightKnee: (&pose, { $0.rightKnee = $1 }),
            .leftAnkle: (&pose, { $0.leftAnkle = $1 }),
            .rightAnkle: (&pose, { $0.rightAnkle = $1 })
        ]
        
        for (jointName, binding) in jointKeys {
            if let recognizedPoint = try? observation.recognizedPoint(jointName),
               recognizedPoint.confidence > 0.3 {
                // El punto Y viene invertido en el sistema de coordenadas estándar de Vision (0,0 es abajo a la izquierda)
                // Lo guardamos tal cual, la UI o el motor lo adaptarán según convenga.
                let keypoint = PoseKeypoint(
                    position: CGPoint(x: recognizedPoint.location.x, y: recognizedPoint.location.y),
                    confidence: Float(recognizedPoint.confidence)
                )
                binding.1(&pose, keypoint)
            }
        }
        
        return pose
    }
}
