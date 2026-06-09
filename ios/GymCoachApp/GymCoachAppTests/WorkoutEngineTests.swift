import XCTest
@testable import GymCoachApp

final class WorkoutEngineTests: XCTestCase {
    
    var engine: WorkoutEngine!
    
    override func setUpWithError() throws {
        super.setUp()
        engine = WorkoutEngine()
    }
    
    override func tearDownWithError() throws {
        engine = nil
        super.tearDown()
    }
    
    // Helper to create a PoseKeypoint
    private func makeKeypoint(x: CGFloat, y: CGFloat, confidence: Float = 0.9) -> PoseKeypoint {
        return PoseKeypoint(position: CGPoint(x: x, y: y), confidence: confidence)
    }
    
    // --- PRUEBA: SENTADILLA CORRECTA ---
    func testCorrectSquatIncrementsRepCount() {
        engine.selectedExercise = .squats
        XCTAssertEqual(engine.repCount, 0)
        
        // 1. Pose de pie (Ángulo de rodilla ~ 180 grados)
        // Hombro: (0.5, 0.8), Cadera: (0.5, 0.5), Rodilla: (0.5, 0.3), Tobillo: (0.5, 0.1) -> Línea vertical recta
        var pose = BodyPose()
        pose.rightShoulder = makeKeypoint(x: 0.5, y: 0.8)
        pose.rightHip = makeKeypoint(x: 0.5, y: 0.5)
        pose.rightKnee = makeKeypoint(x: 0.5, y: 0.3)
        pose.rightAnkle = makeKeypoint(x: 0.5, y: 0.1)
        
        engine.processPose(pose)
        
        // 2. Pose flexionada / profunda (Ángulo de rodilla ~ 90 grados)
        // Hombro: (0.4, 0.5), Cadera: (0.4, 0.3), Rodilla: (0.6, 0.3), Tobillo: (0.6, 0.1)
        // Vector cadera-rodilla: (0.2, 0.0), Vector tobillo-rodilla: (0.0, 0.2) -> Ángulo de 90°
        var deepPose = BodyPose()
        deepPose.rightShoulder = makeKeypoint(x: 0.4, y: 0.5)
        deepPose.rightHip = makeKeypoint(x: 0.4, y: 0.3)
        deepPose.rightKnee = makeKeypoint(x: 0.6, y: 0.3)
        deepPose.rightAnkle = makeKeypoint(x: 0.6, y: 0.1)
        
        engine.processPose(deepPose)
        
        // 3. Volver a estar de pie
        engine.processPose(pose)
        
        XCTAssertEqual(engine.repCount, 1)
        XCTAssertTrue(engine.feedbackMessage.contains("Buen trabajo"))
    }
    
    // --- PRUEBA: FLEXIÓN CON CADERA CAÍDA ---
    func testPushupWithSaggedHipsFlagsError() {
        engine.selectedExercise = .pushups
        
        // Flexión en posición inicial recta (Hombro: 0.2, Codo: 0.15, Muñeca: 0.1)
        // Cadera alineada (Hombro: 0.2, 0.4, Cadera: 0.5, 0.4, Rodilla: 0.8, 0.4) -> Línea recta horizontal (180°)
        var pose = BodyPose()
        pose.rightShoulder = makeKeypoint(x: 0.2, y: 0.4)
        pose.rightElbow = makeKeypoint(x: 0.15, y: 0.25)
        pose.rightWrist = makeKeypoint(x: 0.1, y: 0.1)
        pose.rightHip = makeKeypoint(x: 0.5, y: 0.4)
        pose.rightKnee = makeKeypoint(x: 0.8, y: 0.4)
        
        engine.processPose(pose)
        
        // 2. Bajada con cadera caída (Cadera cae verticalmente a Y = 0.2 mientras que hombros y rodillas están en Y = 0.35)
        // Vector hombro-cadera va hacia abajo y rodilla-cadera también, rompiendo la línea recta
        var badPose = BodyPose()
        badPose.rightShoulder = makeKeypoint(x: 0.2, y: 0.35)
        badPose.rightElbow = makeKeypoint(x: 0.15, y: 0.15)
        badPose.rightWrist = makeKeypoint(x: 0.1, y: 0.1)
        badPose.rightHip = makeKeypoint(x: 0.5, y: 0.18) // Cadera caída
        badPose.rightKnee = makeKeypoint(x: 0.8, y: 0.35)
        
        engine.processPose(badPose)
        
        XCTAssertTrue(engine.feedbackMessage.contains("Alinea tu cadera"))
    }
}
