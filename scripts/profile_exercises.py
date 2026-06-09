import os
import json
import math
import cv2
import numpy as np
import kagglehub
import matplotlib.pyplot as plt

# --- CONFIGURACIÓN Y DESCARGA ---
print("Descargando datasets de Kaggle...")
dataset_1_path = kagglehub.dataset_download("hasyimabdillah/workoutfitness-video")
dataset_2_path = kagglehub.dataset_download("philosopher0808/gym-workoutexercises-video")

print(f"Dataset 1 descargado en: {dataset_1_path}")
print(f"Dataset 2 descargado en: {dataset_2_path}")

# Importación tardía de mediapipe para evitar errores si aún no está instalado
try:
    import mediapipe as mp
except ImportError:
    print("MediaPipe no está instalado. Asegúrate de instalarlo usando el entorno virtual.")

def calculate_angle(a, b, c):
    """Calcula el ángulo en grados en el vértice B formado por los puntos A, B y C."""
    a = np.array(a)  # [x, y]
    b = np.array(b)  # Vértice [x, y]
    c = np.array(c)  # [x, y]
    
    ba = a - b
    bc = c - b
    
    cosine_angle = np.dot(ba, bc) / (np.linalg.norm(ba) * np.linalg.norm(bc) + 1e-6)
    angle = np.arccos(np.clip(cosine_angle, -1.0, 1.0))
    
    return np.degrees(angle)

def calculate_torso_angle(shoulder, hip):
    """Calcula el ángulo de inclinación del torso con respecto a la vertical (eje Y)."""
    # En la pantalla, Y crece hacia abajo. La vertical pura sería dx = 0, dy = 1.
    dx = shoulder[0] - hip[0]
    dy = shoulder[1] - hip[1]
    
    # Ángulo en grados con la vertical
    angle = math.degrees(math.atan2(abs(dx), abs(dy)))
    return angle

def profile_video(video_path, exercise_type, max_frames=500):
    """Procesa un video y extrae las curvas de los ángulos de articulaciones clave."""
    mp_pose = mp.solutions.pose
    pose = mp_pose.Pose(static_image_mode=False, min_detection_confidence=0.5, min_tracking_confidence=0.5)
    
    cap = cv2.VideoCapture(video_path)
    if not cap.isOpened():
        print(f"No se pudo abrir el video: {video_path}")
        return None
        
    angles_history = []
    frames_processed = 0
    
    while cap.isOpened() and frames_processed < max_frames:
        ret, frame = cap.read()
        if not ret:
            break
            
        # Convertir a RGB para MediaPipe
        rgb_frame = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
        results = pose.process(rgb_frame)
        
        if results.pose_landmarks:
            landmarks = results.pose_landmarks.landmark
            
            # Puntos clave normalizados
            h_right = [landmarks[mp_pose.PoseLandmark.RIGHT_HIP.value].x, landmarks[mp_pose.PoseLandmark.RIGHT_HIP.value].y]
            k_right = [landmarks[mp_pose.PoseLandmark.RIGHT_KNEE.value].x, landmarks[mp_pose.PoseLandmark.RIGHT_KNEE.value].y]
            a_right = [landmarks[mp_pose.PoseLandmark.RIGHT_ANKLE.value].x, landmarks[mp_pose.PoseLandmark.RIGHT_ANKLE.value].y]
            s_right = [landmarks[mp_pose.PoseLandmark.RIGHT_SHOULDER.value].x, landmarks[mp_pose.PoseLandmark.RIGHT_SHOULDER.value].y]
            e_right = [landmarks[mp_pose.PoseLandmark.RIGHT_ELBOW.value].x, landmarks[mp_pose.PoseLandmark.RIGHT_ELBOW.value].y]
            w_right = [landmarks[mp_pose.PoseLandmark.RIGHT_WRIST.value].x, landmarks[mp_pose.PoseLandmark.RIGHT_WRIST.value].y]
            
            # Calcular ángulos relevantes según el ejercicio
            knee_angle = calculate_angle(h_right, k_right, a_right)
            hip_angle = calculate_angle(s_right, h_right, k_right)
            elbow_angle = calculate_angle(s_right, e_right, w_right)
            torso_angle = calculate_torso_angle(s_right, h_right)
            
            angles_history.append({
                "frame": frames_processed,
                "knee": knee_angle,
                "hip": hip_angle,
                "elbow": elbow_angle,
                "torso": torso_angle
            })
            
        frames_processed += 1
        
    cap.release()
    pose.close()
    return angles_history

def extract_profile_stats(history, exercise_type):
    """Analiza el historial de ángulos para extraer umbrales recomendados."""
    if not history:
        return {}
        
    knees = [f["knee"] for f in history]
    hips = [f["hip"] for f in history]
    elbows = [f["elbow"] for f in history]
    torsos = [f["torso"] for f in history]
    
    stats = {}
    if exercise_type == "squats":
        # En squats, el punto de máxima flexión es el mínimo ángulo de rodilla
        min_knee = min(knees)
        max_knee = max(knees)
        # La inclinación del torso en la parte más profunda de la sentadilla
        deepest_idx = knees.index(min_knee)
        torso_at_deepest = torsos[deepest_idx]
        
        stats = {
            "knee_angle_range_min": float(min_knee),
            "knee_angle_range_max": float(max_knee),
            "recommended_target_knee_angle": float(min_knee + 10), # Margen de error aceptable
            "max_allowed_torso_angle": float(torso_at_deepest + 15), # Margen de inclinación
            "standard_rep_duration_frames": len(history) // 3  # Estimación gruesa si hay ~3 reps
        }
    elif exercise_type == "pushups":
        # En pushups, el codo se flexiona (mínimo ángulo de codo) y la cadera debe estar alineada (~180 grados)
        min_elbow = min(elbows)
        max_elbow = max(elbows)
        avg_hip_alignment = np.mean(hips)
        
        stats = {
            "elbow_angle_range_min": float(min_elbow),
            "elbow_angle_range_max": float(max_elbow),
            "recommended_target_elbow_angle": float(min_elbow + 15),
            "min_hip_alignment_angle": float(avg_hip_alignment - 20), # Cadera no debe caer
            "max_hip_alignment_angle": float(avg_hip_alignment + 20)
        }
    elif exercise_type == "bicep_curls":
        # En curls de biceps, el codo se flexiona y el codo debe estar estático
        min_elbow = min(elbows)
        max_elbow = max(elbows)
        
        stats = {
            "elbow_angle_range_min": float(min_elbow),
            "elbow_angle_range_max": float(max_elbow),
            "recommended_peak_elbow_angle": float(min_elbow + 10),
            "recommended_extension_elbow_angle": float(max_elbow - 15)
        }
        
    return stats

def main():
    # Buscamos videos de ejemplo en las carpetas descargadas
    # Buscaremos extensiones .mp4 en los paths
    exercises_to_profile = ["squats", "pushups", "bicep_curls"]
    dataset_paths = [dataset_1_path, dataset_2_path]
    
    profiles = {}
    
    for exercise in exercises_to_profile:
        found_video = None
        # Mapeo de nombres de carpetas según el dataset
        folder_keywords = {
            "squats": ["squat", "sentadilla"],
            "pushups": ["pushup", "push-up", "flexion"],
            "bicep_curls": ["curl", "bicep"]
        }
        
        keywords = folder_keywords[exercise]
        
        # Buscar en los datasets
        for base_path in dataset_paths:
            for root, dirs, files in os.walk(base_path):
                # Verificar si alguna carpeta contiene la palabra clave
                if any(kw in root.lower() for kw in keywords):
                    for file in files:
                        if file.lower().endswith(('.mp4', '.avi', '.mov')):
                            found_video = os.path.join(root, file)
                            break
                if found_video:
                    break
            if found_video:
                break
                
        if found_video:
            print(f"Perfilando {exercise} usando el video: {found_video}")
            history = profile_video(found_video, exercise)
            if history:
                stats = extract_profile_stats(history, exercise)
                profiles[exercise] = stats
                print(f"Perfil de {exercise} completado: {stats}")
            else:
                print(f"Error procesando video para {exercise}")
        else:
            print(f"No se encontró un video de ejemplo para {exercise} en los datasets.")
            # Crear perfil por defecto si no hay videos
            if exercise == "squats":
                profiles[exercise] = {
                    "knee_angle_range_min": 75.0,
                    "knee_angle_range_max": 170.0,
                    "recommended_target_knee_angle": 90.0,
                    "max_allowed_torso_angle": 35.0
                }
            elif exercise == "pushups":
                profiles[exercise] = {
                    "elbow_angle_range_min": 70.0,
                    "elbow_angle_range_max": 165.0,
                    "recommended_target_elbow_angle": 85.0,
                    "min_hip_alignment_angle": 160.0,
                    "max_hip_alignment_angle": 185.0
                }
            elif exercise == "bicep_curls":
                profiles[exercise] = {
                    "elbow_angle_range_min": 40.0,
                    "elbow_angle_range_max": 170.0,
                    "recommended_peak_elbow_angle": 55.0,
                    "recommended_extension_elbow_angle": 150.0
                }

    # Guardar perfiles en un archivo JSON en la raíz del proyecto para que la app de iOS lo cargue
    output_path = "exercise_profiles.json"
    with open(output_path, "w") as f:
        json.dump(profiles, f, indent=4)
        
    print(f"Perfiles de ejercicios guardados exitosamente en {output_path}")

if __name__ == "__main__":
    main()
