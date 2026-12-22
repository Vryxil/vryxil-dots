// Reparto del plegado, común al vértice y al fragmento. Cada pliegue arranca un
// poco después que el anterior: la hoja se abre en cascada desde la bisagra.
float foldAngle(float i, float n, float progress, float stagger) {
    float t = clamp(progress * (1.0 + stagger) - stagger * i / max(n, 1.0), 0.0, 1.0);
    float e = 1.0 - (1.0 - t) * (1.0 - t);
    return (1.0 - e) * 1.52;
}
