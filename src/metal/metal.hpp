#ifndef __METAL_BACKEND__
#define __METAL_BACKEND__

#include "../common/gpu.hpp"

struct gpu_info* get_gpu_info_metal(int idx);
void print_gpu_metal(struct gpu_info* gpu);
char* get_str_metal_cores(struct gpu_info* gpu);
char* get_str_metal_eus(struct gpu_info* gpu);
char* get_str_metal_alus(struct gpu_info* gpu);
char* get_str_metal_working_set(struct gpu_info* gpu);
char* get_str_metal_peak_fp16(struct gpu_info* gpu);

#endif
