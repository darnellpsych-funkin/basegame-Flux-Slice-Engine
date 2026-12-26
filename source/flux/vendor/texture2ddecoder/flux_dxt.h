#ifndef FLUX_DXT_H
#define FLUX_DXT_H

/*
 * Flux: pasa una textura comprimida que la tarjeta de video no lee (ASTC, ETC2, BC7...) a DXT, que leen todas las de PC.
 *
 * `kind`, `blockX` y `blockY` son los de flux_texture_decode. `out` tiene que tener lugar para un DXT5: 16 bytes por cada bloque de
 * 4x4. Devuelve 5 si quedó en DXT5, 1 si no tiene transparencia y quedó en DXT1 (usa la primera mitad de `out`) y 0 si no se pudo.
 */
int flux_texture_to_dxt(int kind, const unsigned char *data, int width, int height, int blockX, int blockY, unsigned char *out);

#endif
