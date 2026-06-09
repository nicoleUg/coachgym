import Foundation
import CoreGraphics
import SwiftUI

enum ExerciseType: String, CaseIterable, Identifiable {
    case squats = "Sentadillas"
    case pushups = "Flexiones (Lagartijas)"
    case bicepCurls = "Curls de Bíceps"
    
    var id: String { self.rawValue }
}

enum ExerciseState {
    case standing       // O posición inicial extendida
    case activePhase    // Bajando/subiendo
    case peakHold       // Máxima contracción/profundidad
}

class WorkoutEngine: ObservableObject {
    @Published var selectedExercise: ExerciseType = .squats {
        didSet {
            resetSession()
        }
    }
    
    @Published var repCount = 0
    @Published var feedbackMessage = "¡Listo para empezar! Colócate frente a la cámara."
    @Published var feedbackColor: Color = .green
    @Published var skeletonColor: Color = .green
    
    // Variables para el estado del ejercicio
    private var currentState: ExerciseState = .standing
    private var isCorrectFormInCurrentRep = true
    private var lastSpeakTime: Date = Date.distantPast
    
    // Umbrales dinámicos (cargados por defecto, se pueden ajustar según el perfilado)
    private var kneeThresholdDeep: CGFloat = 100.0  // Debe bajar de aquí para contar sentadilla
    private var torsoMaxTilt: CGFloat = 30.0        // Inclinación máxima de espalda en squats
    private var elbowThresholdPushup: CGFloat = 90.0 // Codo doblado en pushup
    private var hipAlignmentMin: CGFloat = 160.0     // Alineación de cadera en pushup
    private var hipAlignmentMax: CGFloat = 200.0
    private var elbowCurlPeak: CGFloat = 65.0       // Ángulo de codo en curl de biceps máximo
    private var elbowCurlExtend: CGFloat = 145.0    // Extensión completa del brazo
    
    // Callback para mandar alertas de voz (TTS)
    var onFeedbackTriggered: ((String) -> Void)?
    
    func resetSession() {
        repCount = 0
        currentState = .standing
        isCorrectFormInCurrentRep = true
        feedbackMessage = "Alineando articulaciones..."
        feedbackColor = .green
        skeletonColor = .green
    }
    
    func processPose(_ pose: BodyPose) {
        // Aseguramos que tenemos los puntos necesarios según el ejercicio
        switch selectedExercise {
        case .squats:
            processSquat(pose)
        case .pushups:
            processPushup(pose)
        case .bicepCurls:
            processBicepCurl(pose)
        }
    }
    
    // --- LÓGICA DE SENTADILLAS (SQUATS) ---
    private func processSquat(_ pose: BodyPose) {
        // En sentadillas usamos principalmente la pierna derecha (o izquierda si está de perfil, por defecto usamos la más visible o derecha)
        guard let hip = pose.rightHip?.position,
              let knee = pose.rightKnee?.position,
              let ankle = pose.rightAnkle?.position,
              let shoulder = pose.rightShoulder?.position else {
            setFeedback("Asegúrate de que todo tu cuerpo sea visible (Hombro, Cadera, Rodilla y Tobillo)", color: .gray)
            return
        }
        
        let kneeAngle = calculateAngle(a: hip, b: knee, c: ankle)
        let torsoAngle = calculateTorsoAngle(shoulder: shoulder, hip: hip)
        
        // Detección de errores en tiempo real
        if torsoAngle > torsoMaxTilt {
            isCorrectFormInCurrentRep = false
            triggerFeedback("Mantén la espalda más recta", level: .warning)
        }
        
        switch currentState {
        case .standing:
            skeletonColor = .green
            // Para iniciar la sentadilla, el usuario debe estar parado (rodilla recta)
            if kneeAngle > 155.0 {
                setFeedback("Baja la cadera lentamente", color: .green)
                if isCorrectFormInCurrentRep == false {
                    // Si completamos la anterior con error, limpiamos para la nueva
                    isCorrectFormInCurrentRep = true
                }
            } else if kneeAngle < 145.0 {
                currentState = .activePhase
            }
            
        case .activePhase:
            // Evaluamos la profundidad
            if kneeAngle <= kneeThresholdDeep {
                currentState = .peakHold
                triggerFeedback("¡Excelente profundidad! Sube ahora", level: .success)
            } else {
                setFeedback("Baja un poco más...", color: .blue)
            }
            
        case .peakHold:
            // Esperamos a que vuelva a la posición inicial erguida
            if kneeAngle > 155.0 {
                if isCorrectFormInCurrentRep {
                    repCount += 1
                    triggerFeedback("¡Buen trabajo! Rep \(repCount)", level: .success)
                } else {
                    triggerFeedback("Repetición no contada. Corrige tu postura.", level: .error)
                }
                currentState = .standing
                isCorrectFormInCurrentRep = true
            }
        }
    }
    
    // --- LÓGICA DE FLEXIONES (PUSHUPS) ---
    private func processPushup(_ pose: BodyPose) {
        guard let shoulder = pose.rightShoulder?.position,
              let elbow = pose.rightElbow?.position,
              let wrist = pose.rightWrist?.position,
              let hip = pose.rightHip?.position,
              let knee = pose.rightKnee?.position else {
            setFeedback("Colócate de perfil para las flexiones.", color: .gray)
            return
        }
        
        let elbowAngle = calculateAngle(a: shoulder, b: elbow, c: wrist)
        let hipAngle = calculateAngle(a: shoulder, b: hip, c: knee)
        
        // Error común de cadera caída o levantada
        if hipAngle < hipAlignmentMin || hipAngle > hipAlignmentMax {
            isCorrectFormInCurrentRep = false
            triggerFeedback("Alinea tu cadera con el cuerpo", level: .warning)
        }
        
        switch currentState {
        case .standing:
            skeletonColor = .green
            // Posición inicial: brazos estirados
            if elbowAngle > 150.0 {
                setFeedback("Baja el pecho hacia el piso", color: .green)
            } else if elbowAngle < 140.0 {
                currentState = .activePhase
            }
            
        case .activePhase:
            // Verificamos si baja lo suficiente
            if elbowAngle <= elbowThresholdPushup {
                currentState = .peakHold
                triggerFeedback("Empuja hacia arriba", level: .success)
            } else {
                setFeedback("Baja más el pecho...", color: .blue)
            }
            
        case .peakHold:
            // Regresar a la extensión completa
            if elbowAngle > 145.0 {
                if isCorrectFormInCurrentRep {
                    repCount += 1
                    triggerFeedback("¡Repetición \(repCount)!", level: .success)
                } else {
                    triggerFeedback("Corrige la alineación de la cadera.", level: .error)
                }
                currentState = .standing
                isCorrectFormInCurrentRep = true
            }
        }
    }
    
    // --- LÓGICA DE CURL DE BÍCEPS ---
    private func processBicepCurl(_ pose: BodyPose) {
        guard let shoulder = pose.rightShoulder?.position,
              let elbow = pose.rightElbow?.position,
              let wrist = pose.rightWrist?.position else {
            setFeedback("Coloca tu brazo derecho visible ante la cámara.", color: .gray)
            return
        }
        
        let elbowAngle = calculateAngle(a: shoulder, b: elbow, c: wrist)
        
        switch currentState {
        case .standing:
            skeletonColor = .green
            // Brazo completamente extendido al inicio
            if elbowAngle > elbowCurlExtend {
                setFeedback("Sube el peso flexionando el codo", color: .green)
            } else if elbowAngle < 130.0 {
                currentState = .activePhase
            }
            
        case .activePhase:
            if elbowAngle <= elbowCurlPeak {
                currentState = .peakHold
                triggerFeedback("Excelente contracción. Baja controlado", level: .success)
            } else {
                setFeedback("Sube el peso un poco más...", color: .blue)
            }
            
        case .peakHold:
            // Volver a extender
            if elbowAngle >= elbowCurlExtend {
                if isCorrectFormInCurrentRep {
                    repCount += 1
                    triggerFeedback("Repetición \(repCount) hecha", level: .success)
                } else {
                    triggerFeedback("Estira el brazo por completo.", level: .error)
                }
                currentState = .standing
                isCorrectFormInCurrentRep = true
            }
        }
    }
    
    // --- AYUDANTES MATEMÁTICOS ---
    private func calculateAngle(a: CGPoint, b: CGPoint, c: CGPoint) -> CGFloat {
        let ba = CGPoint(x: a.x - b.x, y: a.y - b.y)
        let bc = CGPoint(x: c.x - b.x, y: c.y - b.y)
        
        let dotProduct = ba.x * bc.x + ba.y * bc.y
        let magnitudeA = sqrt(ba.x * ba.x + ba.y * ba.y)
        let magnitudeC = sqrt(bc.x * bc.x + bc.y * bc.y)
        
        guard magnitudeA > 0 && magnitudeC > 0 else { return 0 }
        
        let cosAngle = dotProduct / (magnitudeA * magnitudeC)
        let clampedCos = max(-1.0, min(1.0, cosAngle))
        let angleRad = acos(clampedCos)
        
        return angleRad * 180.0 / .pi
    }
    
    private func calculateTorsoAngle(shoulder: CGPoint, hip: CGPoint) -> CGFloat {
        let dx = shoulder.x - hip.x
        let dy = shoulder.y - hip.y
        
        let angleRad = atan2(abs(dx), abs(dy))
        return angleRad * 180.0 / .pi
    }
    
    // --- CONTROL DE FEEDBACK Y ALERTAS DE VOZ ---
    enum FeedbackLevel {
        case info, success, warning, error
    }
    
    private func setFeedback(_ message: String, color: Color) {
        self.feedbackMessage = message
        self.feedbackColor = color
    }
    
    private func triggerFeedback(_ message: String, level: FeedbackLevel) {
        self.feedbackMessage = message
        
        switch level {
        case .info:
            feedbackColor = .blue
            skeletonColor = .blue
        case .success:
            feedbackColor = .green
            skeletonColor = .green
        case .warning:
            feedbackColor = .yellow
            skeletonColor = .yellow
        case .error:
            feedbackColor = .red
            skeletonColor = .red
        }
        
        // Evitar que el asistente hable repetidamente el mismo mensaje en un lapso de 1.5 segundos
        let now = Date()
        if now.timeIntervalSince(lastSpeakTime) > 1.5 {
            onFeedbackTriggered?(message)
            lastSpeakTime = now
        }
    }
}
