#ifndef __METAL_UARCH__
#define __METAL_UARCH__

#include "../common/uarch.hpp"

struct uarch* get_uarch_metal(const char* gpu_name, const char* io_class);
char* get_str_uarch_metal(struct uarch* arch);
char* get_str_chip_metal(struct uarch* arch);

#endif
