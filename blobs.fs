#version 330

#define MAX_BLOBS 32

uniform float time;
uniform vec2 resolution;
uniform int blobCount;

uniform vec2 blobs[MAX_BLOBS];
uniform float phases[MAX_BLOBS];
uniform float hues[MAX_BLOBS];
uniform float radii[MAX_BLOBS];

uniform vec2 mouse;
uniform vec2 mouseVel;
uniform float dragStrength;
uniform float monochrome;

vec3 hsv2rgb(vec3 c)
{
    vec3 rgb = clamp(abs(mod(c.x * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
    return c.z * mix(vec3(1.0), rgb, c.y);
}

void main()
{
    // Oś Y raylib jest w dół - odwracamy, by pole zgadzało się z pozycjami z CPU
    vec2 p = vec2(gl_FragCoord.x, resolution.y - gl_FragCoord.y);

    float field = 0.0;
    vec3 color = vec3(0.0);
    float weightSum = 0.0;

    // Wir wokół kursora
    float swirl = 0.0;
    if (dragStrength > 0.001)
    {
        float md = length(p - mouse);
        if (md > 1.0)
            swirl = dragStrength * mouseVel.x * exp(-md * md * 0.00005) * 0.45;
    }

    for (int i = 0; i < MAX_BLOBS; i++)
    {
        if (i >= blobCount) break;

        // Obrót punktu próbkowania o kąt wiru
        vec2 pp = p;
        if (swirl != 0.0)
        {
            vec2 rm = p - mouse;
            float ca = cos(swirl);
            float sa = sin(swirl);
            pp = mouse + vec2(rm.x * ca - rm.y * sa, rm.x * sa + rm.y * ca);
        }

        vec2 d = pp - blobs[i];
        float dist = length(d);
        float angle = atan(d.y, d.x);

        // Organiczny kształt
        float wobble = 1.0
            + 0.10  * sin(angle * 3.0 + time * 0.65 + phases[i])
            + 0.045 * sin(angle * 7.0 - time * 0.85 + phases[i] * 1.7)
            + 0.020 * sin(angle * 11.0 + time * 1.2);

        // Fala rozchodząca się od kursora
        if (dragStrength > 0.001)
        {
            vec2 mt = blobs[i] - mouse;
            float md = length(mt);
            wobble += dragStrength * exp(-md * md * 0.00005) * 0.15
                    * sin(angle * 2.0 - atan(mt.y, mt.x) * 2.0 + time * 2.0);
        }

        float radius = radii[i] * wobble;

        // Metaball
        float influence = (radius * radius) / (dist * dist + radius * 0.55);
        field += influence;
        weightSum += influence;

        // Kolor
        float hue = fract((hues[i] + sin(angle) * 35.0 + cos(angle * 2.0) * 20.0
                        + field * 15.0 + time * 10.0) / 360.0);
        color += hsv2rgb(vec3(hue, 0.90, 1.0)) * influence;
    }

    if (weightSum > 0.0001) color /= weightSum;

    // Maska
    float inside = smoothstep(0.82, 1.05, field);

    // Tło: twarda, smolista czerń - zero szumu, zero poświaty
    if (inside < 0.002)
    {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    // Psychodelia
    color += vec3(sin(field * 2.1 + time * 0.8) * 0.12,
                  sin(field * 3.1 - time * 0.6) * 0.15,
                  sin(field * 4.0 + time) * 0.18);

    // Granica (cienka i ciemniejsza, zeby nie rozjasniala tla)
    color += clamp((1.0 - abs(field - 0.95)) * 6.0, 0.0, 1.0) * vec3(0.20);

    // Głębia (ciemniejsze wnetrza, rozjasniony tylko rdzen)
    color *= 0.50 + smoothstep(1.15, 2.8, field) * 0.50;
    color *= inside;

    if (monochrome > 0.5)
        color = vec3(dot(color, vec3(0.299, 0.587, 0.114)));

    // Gleboka gamma: czern zostaje czarna, kolory smoliste i nasycone
    color = pow(max(color, vec3(0.0)), vec3(1.12));
    gl_FragColor = vec4(color, 1.0);
}
