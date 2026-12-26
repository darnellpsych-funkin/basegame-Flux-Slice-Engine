#include "flux_dxt.h"
#include "flux_textures.h"

#include <atomic>
#include <stddef.h>
#include <string.h>
#include <thread>
#include <vector>

#define STB_DXT_IMPLEMENTATION
#define STB_DXT_STATIC
#include "../stb_dxt/stb_dxt.h"

namespace
{
	/* Cuántos bytes ocupa cada bloque. */
	int blockBytes(int kind)
	{
		switch (kind)
		{
			case 0: case 1: case 4: case 10: case 11: case 12: return 8;
			default: return 16;
		}
	}

	/*
	 * Un bloque de 4x4 a DXT5. A los puntos transparentes se les pone el color de los que se ven: si no, los bordes quedan oscuros
	 * al achicar o agrandar la imagen. Devuelve si algún punto es transparente.
	 */
	bool encodeBlock(unsigned char block[64], unsigned char *out)
	{
		unsigned total[3] = {0, 0, 0}, seen = 0;
		bool transparent = false;
		for (int i = 0; i < 64; i += 4)
		{
			if (block[i + 3] < 255) transparent = true;
			if (block[i + 3] == 0) continue;
			for (int c = 0; c < 3; c++) total[c] += block[i + c];
			seen++;
		}
		if (transparent && seen > 0 && seen < 16)
		{
			for (int i = 0; i < 64; i += 4)
			{
				if (block[i + 3] != 0) continue;
				for (int c = 0; c < 3; c++) block[i + c] = (unsigned char) (total[c] / seen);
			}
		}
		stb_compress_dxt_block(out, block, 1, STB_DXT_NORMAL);
		return transparent;
	}
}

int flux_texture_to_dxt(int kind, const unsigned char *data, int width, int height, int blockX, int blockY, unsigned char *out)
{
	if (width <= 0 || height <= 0 || blockX <= 0 || blockY <= 0) return 0;

	/* De a franjas que terminan justo en un bloque de los dos formatos: así no hace falta tener la imagen entera abierta. */
	int stripe = blockY;
	while (stripe % 4 != 0) stripe += blockY;
	while (stripe < 64) stripe *= 2;
	const int stripes = (height + stripe - 1) / stripe;
	const size_t sourceRow = (size_t) ((width + blockX - 1) / blockX) * blockBytes(kind);
	const int columns = (width + 3) / 4;
	const size_t targetRow = (size_t) columns * 16;

	std::atomic<int> next(0);
	std::atomic<bool> failed(false), transparent(false);
	auto work = [&]()
	{
		std::vector<unsigned char> pixels((size_t) width * stripe * 4);
		unsigned char block[64];
		for (int index = next++; index < stripes && !failed; index = next++)
		{
			const int top = index * stripe, rows = height - top < stripe ? height - top : stripe;
			if (!flux_texture_decode(kind, data + sourceRow * (top / blockY), width, rows, blockX, blockY, pixels.data()))
			{
				failed = true;
				return;
			}
			bool found = false;
			for (int by = 0; by < rows; by += 4)
			{
				unsigned char *target = out + targetRow * ((top + by) / 4);
				for (int bx = 0; bx < width; bx += 4, target += 16)
				{
					/* En el borde se repite el último punto. */
					for (int y = 0; y < 4; y++)
					{
						const unsigned char *row = pixels.data() + (size_t) width * 4 * (by + y < rows ? by + y : rows - 1);
						if (bx + 4 <= width) memcpy(block + y * 16, row + (size_t) bx * 4, 16);
						else
							for (int x = 0; x < 4; x++) memcpy(block + y * 16 + x * 4, row + (size_t) (bx + x < width ? bx + x : width - 1) * 4, 4);
					}
					if (encodeBlock(block, target)) found = true;
				}
			}
			if (found) transparent = true;
		}
	};

	unsigned threads = std::thread::hardware_concurrency();
	if (threads > 8) threads = 8;
	if (threads > (unsigned) stripes) threads = (unsigned) stripes;
	std::vector<std::thread> others;
	try
	{
		for (unsigned i = 1; i < threads; i++) others.emplace_back(work);
	}
	catch (...)
	{
		/* Sin más hilos se hace todo en este. */
	}
	work();
	for (size_t i = 0; i < others.size(); i++) others[i].join();
	if (failed) return 0;
	if (transparent) return 5;

	/* Sin transparencia alcanza con los colores: la mitad de cada bloque. */
	const size_t blocks = (size_t) columns * ((height + 3) / 4);
	for (size_t i = 0; i < blocks; i++) memmove(out + i * 8, out + i * 16 + 8, 8);
	return 1;
}
