"""Entrena el asistente del comprador de CassyFood (Proyecto 2) — enfoque híbrido.

1. Clasificador de intenciones (scikit-learn):
       texto del comprador → intención
   Pipeline: FeatureUnion(TF-IDF de palabras 1-2 + TF-IDF de caracteres 2-5)
             + LogisticRegression.
   Los n-gramas de caracteres toleran faltas de ortografía («pedidoo», «ermetico»).

2. Índice de recuperación del corpus de CassyFood (RAG ligero):
       corpus/*.md partido por secciones «## …» → TF-IDF → matriz
   El backend busca el fragmento más parecido a la pregunta y responde con ese
   texto (no inventa políticas que no estén escritas).

Se entrena fuera de la petición HTTP. Django solo carga los .joblib.

Uso:
    python entrenar_asistente.py
    python entrenar_asistente.py --salida ../../cocina/empaques/modelo
"""
import argparse
import re
from pathlib import Path

import joblib
import pandas as pd
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, classification_report
from sklearn.metrics.pairwise import linear_kernel
from sklearn.model_selection import train_test_split
from sklearn.pipeline import FeatureUnion, Pipeline

AQUI = Path(__file__).resolve().parent

# Palabras vacías mínimas en español (para el índice del corpus).
PALABRAS_VACIAS = [
    "a", "al", "algo", "como", "con", "cual", "cuando", "de", "del", "donde",
    "el", "en", "es", "esta", "hay", "la", "las", "lo", "los", "me", "mi",
    "mis", "no", "o", "para", "por", "puedo", "que", "se", "si", "su", "sus",
    "te", "tu", "un", "una", "y", "ya", "yo",
]


def construir_clasificador():
    return Pipeline([
        ("rasgos", FeatureUnion([
            ("palabras", TfidfVectorizer(
                strip_accents="unicode", lowercase=True, ngram_range=(1, 2), sublinear_tf=True,
            )),
            ("caracteres", TfidfVectorizer(
                strip_accents="unicode", lowercase=True, analyzer="char_wb",
                ngram_range=(2, 5), sublinear_tf=True,
            )),
        ])),
        ("clf", LogisticRegression(max_iter=3000, C=8, class_weight="balanced")),
    ])


def entrenar_intenciones(ruta_csv):
    datos = pd.read_csv(ruta_csv)
    print(f"Dataset de intenciones: {len(datos)} frases, {datos['intencion'].nunique()} intenciones")
    print(datos["intencion"].value_counts().to_string(), "\n")

    X_entrena, X_prueba, y_entrena, y_prueba = train_test_split(
        datos["texto"], datos["intencion"],
        test_size=0.25, random_state=42, stratify=datos["intencion"],
    )
    modelo = construir_clasificador()
    modelo.fit(X_entrena, y_entrena)

    predichas = modelo.predict(X_prueba)
    exactitud = accuracy_score(y_prueba, predichas)
    reporte = classification_report(y_prueba, predichas, zero_division=0)
    print(f"Exactitud en prueba (25 %): {exactitud:.3f}")
    print(reporte)

    # El artefacto final se reentrena con todas las frases (más ejemplos).
    final = construir_clasificador()
    final.fit(datos["texto"], datos["intencion"])
    return final, exactitud, reporte


def partir_corpus(carpeta):
    """Cada sección «## Título» de cada .md es un fragmento (chunk)."""
    fragmentos = []
    for archivo in sorted(Path(carpeta).glob("*.md")):
        texto = archivo.read_text(encoding="utf-8")
        for bloque in re.split(r"^## ", texto, flags=re.M)[1:]:
            titulo, _, cuerpo = bloque.partition("\n")
            cuerpo = " ".join(cuerpo.split())
            if cuerpo:
                fragmentos.append({
                    "documento": archivo.stem,
                    "titulo": titulo.strip(),
                    "texto": cuerpo,
                })
    return fragmentos


def construir_indice(carpeta):
    fragmentos = partir_corpus(carpeta)
    # Palabras + n-gramas de caracteres: «domingo» encuentra «domingos» y
    # «empaque» encuentra «empaques» sin necesidad de un lematizador.
    vectorizador = FeatureUnion([
        ("palabras", TfidfVectorizer(
            strip_accents="unicode", lowercase=True, ngram_range=(1, 2),
            sublinear_tf=True, stop_words=PALABRAS_VACIAS,
        )),
        ("caracteres", TfidfVectorizer(
            strip_accents="unicode", lowercase=True, analyzer="char_wb",
            ngram_range=(3, 5), sublinear_tf=True,
        )),
    ])
    # Se indexa el título dos veces: pesa más que el cuerpo.
    matriz = vectorizador.fit_transform(
        [f"{f['titulo']} {f['titulo']} {f['texto']}" for f in fragmentos]
    )
    print(f"Corpus: {len(fragmentos)} fragmentos de "
          f"{len({f['documento'] for f in fragmentos})} documentos")
    return {"vectorizador": vectorizador, "matriz": matriz, "fragmentos": fragmentos}


def evaluar_recuperacion(indice, ruta_csv):
    """Top-1: ¿el fragmento más parecido viene del documento esperado?"""
    preguntas = pd.read_csv(ruta_csv)
    aciertos = 0
    for _, fila in preguntas.iterrows():
        similitudes = linear_kernel(
            indice["vectorizador"].transform([fila["pregunta"]]), indice["matriz"]
        ).ravel()
        mejor = indice["fragmentos"][similitudes.argmax()]
        acierto = mejor["documento"] == fila["documento"]
        aciertos += acierto
        marca = "ok " if acierto else "MAL"
        print(f"  [{marca}] {fila['pregunta']!r} → {mejor['documento']} / {mejor['titulo']}")
    precision = aciertos / len(preguntas)
    print(f"Recuperación top-1: {aciertos}/{len(preguntas)} = {precision:.3f}\n")
    return precision


def main():
    parser = argparse.ArgumentParser(description="Entrena el asistente del comprador.")
    parser.add_argument("--datos", default=str(AQUI / "preguntas_comprador.csv"))
    parser.add_argument("--corpus", default=str(AQUI / "corpus"))
    parser.add_argument("--recuperacion", default=str(AQUI / "preguntas_recuperacion.csv"))
    parser.add_argument(
        "--salida",
        default=str(AQUI.parent.parent / "cocina" / "empaques" / "modelo"),
        help="carpeta donde se guardan modelo_asistente.joblib y corpus_asistente.joblib",
    )
    args = parser.parse_args()

    print("=== 1. Clasificador de intenciones ===")
    modelo, exactitud, reporte = entrenar_intenciones(args.datos)

    print("=== 2. Índice del corpus ===")
    indice = construir_indice(args.corpus)
    precision = evaluar_recuperacion(indice, args.recuperacion)

    salida = Path(args.salida)
    salida.mkdir(parents=True, exist_ok=True)
    joblib.dump(modelo, salida / "modelo_asistente.joblib")
    joblib.dump(indice, salida / "corpus_asistente.joblib")
    (AQUI / "metricas_asistente.txt").write_text(
        f"Exactitud del clasificador (25 % de prueba): {exactitud:.3f}\n\n{reporte}\n"
        f"Recuperación top-1 del corpus: {precision:.3f}\n",
        encoding="utf-8",
    )
    print(f"Guardado: {salida / 'modelo_asistente.joblib'}")
    print(f"Guardado: {salida / 'corpus_asistente.joblib'}")
    print(f"Métricas: {AQUI / 'metricas_asistente.txt'}")


if __name__ == "__main__":
    main()
