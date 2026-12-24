// C entry point for libsquish so tools/encode_blp.py can call it through ctypes.
#include <squish.h>
extern "C" void compress_dxt1(const unsigned char *rgba, int width, int height, unsigned char *blocks) {
    squish::CompressImage(rgba, width, height, blocks, squish::kDxt1 | squish::kColourIterativeClusterFit);
}
