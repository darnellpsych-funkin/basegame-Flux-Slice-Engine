# texture2ddecoder

El lector de texturas comprimidas de [K0lb3/texture2ddecoder](https://github.com/K0lb3/texture2ddecoder) 1.0.6 (licencia MIT,
ver `LICENSE`), sin cambios. Lo usa `flux.textures.FluxTextureDecoder` para abrir en la PC las texturas de teléfono y al revés.

De dónde sale cada parte (todas MIT):

- `astc.cpp` y `etc.cpp`: [Ishotihadus/mikunyan](https://github.com/Ishotihadus/mikunyan)
- `bcn.cpp`: [Perfare/AssetStudio](https://github.com/Perfare/AssetStudio)
- `fp16`: [Maratyszcza/FP16](https://github.com/Maratyszcza/FP16)

De Flux Slice: `flux_textures.cpp`, `flux_textures.h` y `textures.xml` (el puente con el juego, y los formatos BC1, BC2 y BC3), y
`flux_dxt.cpp` y `flux_dxt.h` (pasan las texturas a DXT con `../stb_dxt`).
