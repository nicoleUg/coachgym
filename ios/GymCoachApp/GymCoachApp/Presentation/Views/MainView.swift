import SwiftUI

// --- LOGO PERSONALIZADO DE NEOCOACH (DIBUJADO DESDE EL SVG) ---
struct NeoCoachLogo: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let scaleX = rect.width / 100.0
        let scaleY = rect.height / 100.0
        
        // Dibujar la "N" estilizada
        path.move(to: CGPoint(x: 20 * scaleX, y: 30 * scaleY))
        path.addLine(to: CGPoint(x: 40 * scaleX, y: 30 * scaleY))
        path.addLine(to: CGPoint(x: 50 * scaleX, y: 45 * scaleY))
        path.addLine(to: CGPoint(x: 60 * scaleX, y: 30 * scaleY))
        path.addLine(to: CGPoint(x: 80 * scaleX, y: 30 * scaleY))
        path.addLine(to: CGPoint(x: 80 * scaleX, y: 70 * scaleY))
        path.addLine(to: CGPoint(x: 65 * scaleX, y: 70 * scaleY))
        path.addLine(to: CGPoint(x: 65 * scaleX, y: 50 * scaleY))
        path.addLine(to: CGPoint(x: 50 * scaleX, y: 65 * scaleY))
        path.addLine(to: CGPoint(x: 35 * scaleX, y: 50 * scaleY))
        path.addLine(to: CGPoint(x: 35 * scaleX, y: 70 * scaleY))
        path.addLine(to: CGPoint(x: 20 * scaleX, y: 70 * scaleY))
        path.closeSubpath()
        
        // Dibujar el círculo inferior (cx=50, cy=85, r=5)
        let dotDiameter = 10.0 * scaleX
        let dotRect = CGRect(
            x: 50 * scaleX - (dotDiameter / 2),
            y: 85 * scaleY - (dotDiameter / 2),
            width: dotDiameter,
            height: dotDiameter
        )
        path.addEllipse(in: dotRect)
        
        return path
    }
}

// --- COLORES CORPORATIVOS NEOCOACH ---
struct NeoColor {
    static let primary = Color(red: 0.765, green: 0.957, blue: 0.0)      // #c3f400 / #ccff00 (Lime)
    static let background = Color(red: 0.075, green: 0.075, blue: 0.075) // #131313 (Dark Background)
    static let surface = Color(red: 0.11, green: 0.11, blue: 0.12)       // #1c1c1e (Card Surface)
    static let text = Color(red: 0.886, green: 0.886, blue: 0.886)       // #e2e2e2 (Off-white)
    static let outline = Color(red: 0.27, green: 0.27, blue: 0.29)       // #444933 / Gray
}

struct MainView: View {
    @StateObject private var viewModel = WorkoutViewModel()
    @State private var isTraining = false
    @State private var pulseActive = false
    
    var body: some View {
        ZStack {
            // Fondo oscuro premium
            NeoColor.background
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                // Barra Superior (TopAppBar)
                TopAppBar()
                
                // Selector de Ejercicios en Horizontal Chips (Deportivo y moderno)
                if !isTraining {
                    ExerciseSelectorBar(selectedExercise: $viewModel.workoutEngine.selectedExercise)
                        .padding(.horizontal)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // Visor de Cámara y Esqueleto
                ZStack {
                    if isTraining, let frame = viewModel.currentFrame {
                        GeometryReader { geometry in
                            let size = geometry.size
                            
                            Image(decorative: frame, scale: 1.0, orientation: .up)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: size.width, height: size.height)
                                .clipped()
                                .cornerRadius(24)
                            
                            // Capa de Esqueleto con el color de NeoCoach (o color de error del motor)
                            if let pose = viewModel.currentPose {
                                let drawColor = viewModel.workoutEngine.skeletonColor == .green ? NeoColor.primary : viewModel.workoutEngine.skeletonColor
                                SkeletonView(pose: pose, size: size, color: drawColor)
                            }
                        }
                        .cornerRadius(24)
                        .overlay(
                            RoundedRectangle(cornerRadius: 24)
                                .stroke(Color.white.opacity(0.05), lineWidth: 1.5)
                        )
                        
                        // Etiqueta flotante de "EN VIVO"
                        VStack {
                            HStack {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(Color.red)
                                        .frame(width: 8, height: 8)
                                        .opacity(pulseActive ? 0.4 : 1.0)
                                        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: pulseActive)
                                    Text("CÁMARA ACTIVA")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.6))
                                .cornerRadius(20)
                                
                                Spacer()
                            }
                            .padding([.top, .leading], 16)
                            Spacer()
                        }
                        .onAppear {
                            pulseActive = true
                        }
                    } else {
                        // Vista de espera
                        PlaceholderCameraView(isTraining: $isTraining) {
                            startWorkout()
                        }
                    }
                    
                    // Banner de instrucciones/corrección del coach
                    if isTraining {
                        VStack {
                            Spacer()
                            FeedbackBanner(
                                message: viewModel.workoutEngine.feedbackMessage,
                                color: viewModel.workoutEngine.feedbackColor
                            )
                            .padding(.bottom, 20)
                        }
                    }
                }
                .padding(.horizontal)
                
                // Panel de Control HUD
                HUDControlPanel(
                    selectedExercise: viewModel.workoutEngine.selectedExercise,
                    repCount: viewModel.workoutEngine.repCount,
                    isTraining: isTraining,
                    onToggleTraining: {
                        if isTraining {
                            stopWorkout()
                        } else {
                            startWorkout()
                        }
                    }
                )
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
        }
        .onDisappear {
            stopWorkout()
        }
    }
    
    private func startWorkout() {
        isTraining = true
        viewModel.startSession()
    }
    
    private func stopWorkout() {
        isTraining = false
        viewModel.stopSession()
    }
}

// --- SUBVISTAS COMPONENTIZADAS ---

struct TopAppBar: View {
    var body: some View {
        HStack(spacing: 12) {
            // Logotipo de NeoCoach
            NeoCoachLogo()
                .fill(NeoColor.primary)
                .frame(width: 32, height: 32)
                
            Text("NeoCoach")
                .font(.system(size: 20, weight: .black, design: .default))
                .foregroundColor(.white)
                .tracking(0.5)
            
            Spacer()
            
            // Imagen de Perfil Deportiva
            Image(systemName: "person.crop.circle.fill")
                .font(.title2)
                .foregroundColor(NeoColor.text)
                .frame(width: 36, height: 36)
                .background(NeoColor.surface)
                .clipShape(Circle())
                .overlay(
                    Circle().stroke(NeoColor.primary, lineWidth: 1.5)
                )
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .frame(height: 60)
    }
}

struct ExerciseSelectorBar: View {
    @Binding var selectedExercise: ExerciseType
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(ExerciseType.allCases) { exercise in
                    let isSelected = selectedExercise == exercise
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedExercise = exercise
                        }
                    }) {
                        Text(exercise.rawValue)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(isSelected ? .black : .white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(isSelected ? NeoColor.primary : NeoColor.surface)
                            .cornerRadius(20)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(isSelected ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                            )
                    }
                }
            }
        }
    }
}

struct HUDControlPanel: View {
    let selectedExercise: ExerciseType
    let repCount: Int
    let isTraining: Bool
    let onToggleTraining: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ACTIVIDAD ACTUAL")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(NeoColor.primary)
                        .tracking(1.0)
                    
                    Text(selectedExercise.rawValue)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
                
                Spacer()
                
                // Indicador de modo
                HStack(spacing: 4) {
                    Circle()
                        .fill(isTraining ? NeoColor.primary : Color.gray)
                        .frame(width: 6, height: 6)
                    Text(isTraining ? "ENTRENANDO" : "EN ESPERA")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.gray)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.03))
                .cornerRadius(8)
            }
            .padding(.horizontal)
            .padding(.top, 14)
            
            Divider()
                .background(Color.white.opacity(0.06))
            
            HStack {
                // Contador de repeticiones estilo premium
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(repCount)")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: NeoColor.primary.opacity(0.15), radius: 8, x: 0, y: 0)
                    Text("REPETICIONES")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.gray)
                        .tracking(0.5)
                }
                
                Spacer()
                
                // Botón de Acción Principal
                Button(action: onToggleTraining) {
                    HStack(spacing: 8) {
                        Image(systemName: isTraining ? "pause.fill" : "play.fill")
                        Text(isTraining ? "PAUSAR" : "COMENZAR")
                    }
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(isTraining ? .white : .black)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 16)
                    .background(isTraining ? Color.red : NeoColor.primary)
                    .cornerRadius(18)
                    .shadow(color: (isTraining ? Color.red : NeoColor.primary).opacity(0.25), radius: 10, x: 0, y: 5)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 14)
        }
        .background(NeoColor.surface.opacity(0.85))
        .cornerRadius(24)
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}

struct FeedbackBanner: View {
    let message: String
    let color: Color
    
    var body: some View {
        let displayColor = color == .green ? NeoColor.primary : color
        
        Text(message.uppercased())
            .font(.system(size: 12, weight: .black))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(NeoColor.surface.opacity(0.9))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(displayColor, lineWidth: 2)
                    )
            )
            .padding(.horizontal, 24)
            .shadow(color: displayColor.opacity(0.2), radius: 12, x: 0, y: 6)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: message)
    }
}

struct PlaceholderCameraView: View {
    @Binding var isTraining: Bool
    var action: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "figure.strengthtraining.functional")
                .font(.system(size: 72))
                .foregroundStyle(
                    LinearGradient(
                        colors: [NeoColor.primary, .white],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            
            VStack(spacing: 8) {
                Text("CONECTA CON TU CUERPO")
                    .font(.system(size: 18, weight: .black))
                    .foregroundColor(.white)
                
                Text("Ubica el celular de forma vertical. NeoCoach evaluará tu alineación y rango de movimiento mediante inteligencia artificial en tiempo real.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 32)
            }
            
            Button(action: action) {
                Text("ACTIVAR CÁMARA")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(.black)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 14)
                    .background(NeoColor.primary)
                    .cornerRadius(16)
                    .shadow(color: NeoColor.primary.opacity(0.3), radius: 12, x: 0, y: 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeoColor.surface)
        .cornerRadius(24)
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.04), lineWidth: 1.5)
        )
    }
}
