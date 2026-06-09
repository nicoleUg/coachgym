import Foundation
import AVFoundation

class SpeechSynthesizer {
    private let synthesizer = AVSpeechSynthesizer()
    
    func speak(_ text: String) {
        // Detener cualquier voz en curso para reproducir la nueva de forma inmediata
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        
        let utterance = AVSpeechUtterance(string: text)
        // Intentar usar voz en español
        utterance.voice = AVSpeechSynthesisVoice(language: "es-ES") ?? AVSpeechSynthesisVoice(language: "es-MX")
        utterance.rate = 0.55 // Velocidad de habla natural y clara durante el entrenamiento
        utterance.pitchMultiplier = 1.0
        
        synthesizer.speak(utterance)
    }
}
