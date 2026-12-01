#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <Metal/Metal.h>

#include <sys/sysctl.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

#include "../common/global.hpp"
#include "../common/gpu.hpp"
#include "metal.hpp"
#include "uarch.hpp"

enum {
  UARCH_APPLE_UNKNOWN = 0,
  UARCH_APPLE_G13,  // M1 family (Apple 7, 5nm)
  UARCH_APPLE_G14,  // M2 family (Apple 8, 5nm)
  UARCH_APPLE_G15,  // M3 family (Apple 9, 3nm)
  UARCH_APPLE_G16,  // M4 family (Apple 9+, 3nm)
  UARCH_APPLE_G17,  // M5 family (3nm)
};

static char* dup_cstr(const char* s) {
  if(s == NULL) return NULL;
  size_t len = strlen(s);
  char* out = (char*) emalloc(len + 1);
  memcpy(out, s, len + 1);
  return out;
}

static uint64_t get_system_memory_bytes() {
  uint64_t mem = 0;
  size_t len = sizeof(mem);
  if(sysctlbyname("hw.memsize", &mem, &len, NULL, 0) == 0) {
    return mem;
  }
  return 0;
}

// Read Apple Silicon GPU core count and IOClass (e.g. AGXAcceleratorG16G) from IOKit
static void query_agx_iokit(int32_t* out_cores, std::string* out_io_class) {
  *out_cores = -1;
  out_io_class->clear();

  io_iterator_t iterator = 0;
  CFMutableDictionaryRef matching = IOServiceMatching("AGXAccelerator");
  if(matching == NULL) return;

  kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator);
  if(kr != KERN_SUCCESS) return;

  io_object_t service = IOIteratorNext(iterator);
  if(service != 0) {
    io_name_t class_name;
    if(IOObjectGetClass(service, class_name) == KERN_SUCCESS) {
      *out_io_class = class_name;
    }

    CFTypeRef cores_ref = IORegistryEntryCreateCFProperty(
      service, CFSTR("gpu-core-count"), kCFAllocatorDefault, 0
    );
    if(cores_ref != NULL) {
      if(CFGetTypeID(cores_ref) == CFNumberGetTypeID()) {
        int32_t cores = 0;
        if(CFNumberGetValue((CFNumberRef)cores_ref, kCFNumberSInt32Type, &cores) && cores > 0) {
          *out_cores = cores;
        }
      }
      CFRelease(cores_ref);
    }
    IOObjectRelease(service);
  }
  IOObjectRelease(iterator);
}

// Read Apple Silicon GPU max clock (MHz) from IOKit pmgr voltage-states9
static int64_t query_gpu_max_freq_mhz_iokit() {
  io_iterator_t iterator = 0;
  CFMutableDictionaryRef matching = IOServiceMatching("AppleARMIODevice");
  if(matching == NULL) return UNKNOWN_FREQ;

  kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator);
  if(kr != KERN_SUCCESS) return UNKNOWN_FREQ;

  int64_t max_mhz = UNKNOWN_FREQ;
  io_object_t service = 0;
  while((service = IOIteratorNext(iterator)) != 0) {
    io_name_t name;
    if(IORegistryEntryGetName(service, name) == KERN_SUCCESS && strcmp(name, "pmgr") == 0) {
      CFTypeRef vs_ref = IORegistryEntryCreateCFProperty(
        service, CFSTR("voltage-states9"), kCFAllocatorDefault, 0
      );
      if(vs_ref != NULL) {
        if(CFGetTypeID(vs_ref) == CFDataGetTypeID()) {
          CFDataRef data = (CFDataRef)vs_ref;
          CFIndex len = CFDataGetLength(data);
          const uint8_t* bytes = CFDataGetBytePtr(data);
          uint32_t best_hz = 0;
          for(CFIndex i = 0; i + 8 <= len; i += 8) {
            uint32_t freq_hz = 0;
            memcpy(&freq_hz, bytes + i, sizeof(uint32_t));
            if(freq_hz > best_hz) best_hz = freq_hz;
          }
          if(best_hz > 0) {
            max_mhz = (int64_t)((best_hz + 500000ULL) / 1000000ULL);
          }
        }
        CFRelease(vs_ref);
      }
      IOObjectRelease(service);
      break;
    }
    IOObjectRelease(service);
  }
  IOObjectRelease(iterator);
  return max_mhz;
}

static void infer_apple_memory_specs(const char* name, MEMTYPE* mem_type, int32_t* bus_width) {
  *mem_type = MEMTYPE_LPDDR5;
  *bus_width = 128;
  if(name == NULL) return;

  std::string n(name);
  bool is_m1 = (n.find("M1") != std::string::npos);
  bool is_m2 = (n.find("M2") != std::string::npos);
  bool is_m3 = (n.find("M3") != std::string::npos);
  bool is_m4 = (n.find("M4") != std::string::npos);
  bool is_m5 = (n.find("M5") != std::string::npos);
  bool is_pro = (n.find("Pro") != std::string::npos);
  bool is_max = (n.find("Max") != std::string::npos);
  bool is_ultra = (n.find("Ultra") != std::string::npos);

  if(is_m1) {
    *mem_type = is_pro || is_max || is_ultra ? MEMTYPE_LPDDR5 : MEMTYPE_LPDDR4X;
    if(is_ultra) *bus_width = 1024;
    else if(is_max) *bus_width = 512;
    else if(is_pro) *bus_width = 256;
    else *bus_width = 128;
  }
  else if(is_m2) {
    *mem_type = MEMTYPE_LPDDR5;
    if(is_ultra) *bus_width = 1024;
    else if(is_max) *bus_width = 512;
    else if(is_pro) *bus_width = 256;
    else *bus_width = 128;
  }
  else if(is_m3) {
    *mem_type = MEMTYPE_LPDDR5;
    if(is_ultra) *bus_width = 1024;
    else if(is_max) *bus_width = 512;
    else if(is_pro) *bus_width = 192;
    else *bus_width = 128;
  }
  else if(is_m4 || is_m5) {
    *mem_type = MEMTYPE_LPDDR5X;
    if(is_ultra) *bus_width = 1024;
    else if(is_max) *bus_width = 512;
    else if(is_pro) *bus_width = 256;
    else *bus_width = 128;
  }
}

struct uarch* get_uarch_metal(const char* gpu_name, const char* io_class) {
  struct uarch* arch = (struct uarch*) ecalloc(1, sizeof(struct uarch));
  arch->process = UNK;
  arch->uarch = UARCH_APPLE_UNKNOWN;

  std::string name = gpu_name ? gpu_name : "";
  std::string cls = io_class ? io_class : "";

  if(cls.find("G17") != std::string::npos || name.find("M5") != std::string::npos) {
    arch->uarch = UARCH_APPLE_G17;
    arch->process = 3;
    arch->uarch_str = dup_cstr("Apple G17");
    arch->chip_str = dup_cstr(cls.empty() ? "Apple G17" : cls.c_str());
  }
  else if(cls.find("G16") != std::string::npos || name.find("M4") != std::string::npos) {
    arch->uarch = UARCH_APPLE_G16;
    arch->process = 3;
    arch->uarch_str = dup_cstr("Apple G16");
    arch->chip_str = dup_cstr(cls.empty() ? "Apple G16" : cls.c_str());
  }
  else if(cls.find("G15") != std::string::npos || name.find("M3") != std::string::npos) {
    arch->uarch = UARCH_APPLE_G15;
    arch->process = 3;
    arch->uarch_str = dup_cstr("Apple G15");
    arch->chip_str = dup_cstr(cls.empty() ? "Apple G15" : cls.c_str());
  }
  else if(cls.find("G14") != std::string::npos || name.find("M2") != std::string::npos) {
    arch->uarch = UARCH_APPLE_G14;
    arch->process = 5;
    arch->uarch_str = dup_cstr("Apple G14");
    arch->chip_str = dup_cstr(cls.empty() ? "Apple G14" : cls.c_str());
  }
  else if(cls.find("G13") != std::string::npos || name.find("M1") != std::string::npos) {
    arch->uarch = UARCH_APPLE_G13;
    arch->process = 5;
    arch->uarch_str = dup_cstr("Apple G13");
    arch->chip_str = dup_cstr(cls.empty() ? "Apple G13" : cls.c_str());
  }
  else {
    arch->uarch_str = dup_cstr("Apple Metal GPU");
    arch->chip_str = dup_cstr(cls.empty() ? STRING_UNKNOWN : cls.c_str());
  }

  return arch;
}

char* get_str_uarch_metal(struct uarch* arch) {
  return arch->uarch_str ? arch->uarch_str : dup_cstr(STRING_UNKNOWN);
}

char* get_str_chip_metal(struct uarch* arch) {
  return arch->chip_str;
}

static std::string detect_metal_family(id<MTLDevice> device) {
  std::string fam = "Apple Silicon";
  if([device supportsFamily:MTLGPUFamilyApple9]) fam = "Apple 9";
  else if([device supportsFamily:MTLGPUFamilyApple8]) fam = "Apple 8";
  else if([device supportsFamily:MTLGPUFamilyApple7]) fam = "Apple 7";

  if([device supportsFamily:MTLGPUFamilyMetal3]) {
    fam += " (Metal 3)";
  }
  return fam;
}

static std::string detect_metal_features(id<MTLDevice> device, struct uarch* arch) {
  std::string feats;
  auto add = [&](const char* item) {
    if(!feats.empty()) feats += ", ";
    feats += item;
  };
  if([device supportsRaytracing]) add("HW RT");
  if(arch->uarch == UARCH_APPLE_G15 || arch->uarch == UARCH_APPLE_G16 || arch->uarch == UARCH_APPLE_G17) {
    add("Dynamic Caching");
    add("Mesh");
  }
  else if([device supportsFamily:MTLGPUFamilyApple7]) {
    add("Mesh");
  }
  if(feats.empty()) feats = "Metal";
  return feats;
}

struct gpu_info* get_gpu_info_metal(int idx) {
  @autoreleasepool {
    NSArray<id<MTLDevice>>* devices = MTLCopyAllDevices();
    if(devices == nil || idx < 0 || (NSUInteger)idx >= [devices count]) {
      return NULL;
    }

    id<MTLDevice> device = devices[(NSUInteger)idx];
    const char* dev_name = [[device name] UTF8String];

    int32_t gpu_cores = -1;
    std::string io_class;
    query_agx_iokit(&gpu_cores, &io_class);
    int64_t freq_mhz = query_gpu_max_freq_mhz_iokit();

    struct gpu_info* gpu = (struct gpu_info*) ecalloc(1, sizeof(struct gpu_info));
    gpu->idx = idx;
    gpu->vendor = GPU_VENDOR_APPLE;
    gpu->name = dup_cstr(dev_name ? dev_name : "Apple GPU");
    gpu->arch = get_uarch_metal(gpu->name, io_class.c_str());
    gpu->freq = freq_mhz;

    gpu->mem = (struct memory*) ecalloc(1, sizeof(struct memory));
    uint64_t sys_mem = get_system_memory_bytes();
    uint64_t working_set = [device recommendedMaxWorkingSetSize];
    gpu->mem->size_bytes = (int64_t)(sys_mem > 0 ? sys_mem : working_set);
    infer_apple_memory_specs(gpu->name, &gpu->mem->type, &gpu->mem->bus_width);
    gpu->mem->lds_size = (int32_t)[device maxThreadgroupMemoryLength];
    gpu->mem->freq = UNKNOWN_FREQ;

    gpu->topo_m = (struct topology_m*) ecalloc(1, sizeof(struct topology_m));
    gpu->topo_m->gpu_cores = gpu_cores;
    gpu->topo_m->execution_units = (gpu_cores > 0) ? (gpu_cores * 16) : -1;
    gpu->topo_m->fp32_alus = (gpu_cores > 0) ? (gpu_cores * 128) : -1;
    gpu->topo_m->working_set_bytes = (int64_t)working_set;
    gpu->topo_m->metal_family = dup_cstr(detect_metal_family(device).c_str());
    gpu->topo_m->features = dup_cstr(detect_metal_features(device, gpu->arch).c_str());

    if(gpu->topo_m->fp32_alus > 0 && freq_mhz > 0) {
      // Peak FP32 = ALUs * 2 (FMA) * freq_Hz; FP16 = 2x FP32 on Apple Silicon
      gpu->peak_performance = (int64_t)gpu->topo_m->fp32_alus * 2LL * freq_mhz * 1000000LL;
      gpu->topo_m->peak_performance_fp16 = gpu->peak_performance * 2LL;
    }
    else {
      gpu->peak_performance = -1;
      gpu->topo_m->peak_performance_fp16 = -1;
    }

    return gpu;
  }
}

void print_gpu_metal(struct gpu_info* gpu) {
  printf("%s (%d GPU cores, Metal)\n",
         gpu->name,
         gpu->topo_m ? gpu->topo_m->gpu_cores : -1);
}

char* get_str_metal_cores(struct gpu_info* gpu) {
  return get_str_generic(gpu->topo_m ? gpu->topo_m->gpu_cores : -1);
}

char* get_str_metal_eus(struct gpu_info* gpu) {
  return get_str_generic(gpu->topo_m ? gpu->topo_m->execution_units : -1);
}

char* get_str_metal_alus(struct gpu_info* gpu) {
  return get_str_generic(gpu->topo_m ? gpu->topo_m->fp32_alus : -1);
}

char* get_str_metal_working_set(struct gpu_info* gpu) {
  if(gpu->topo_m == NULL || gpu->topo_m->working_set_bytes <= 0) {
    return dup_cstr(STRING_UNKNOWN);
  }
  double gib = (double)gpu->topo_m->working_set_bytes / (double)(1ULL << 30);
  char* str = (char*) emalloc(32);
  snprintf(str, 32, "%.1f GiB", gib);
  return str;
}

char* get_str_metal_peak_fp16(struct gpu_info* gpu) {
  int64_t pp = gpu->topo_m ? gpu->topo_m->peak_performance_fp16 : -1;
  if(pp < 0) return dup_cstr(STRING_UNKNOWN);
  double flopsd = (double)pp;
  char* str = (char*) ecalloc(24, sizeof(char));
  if(flopsd >= 1000000000000.0)
    snprintf(str, 24, "%.2f TFLOP/s", flopsd / 1000000000000.0);
  else if(flopsd >= 1000000000.0)
    snprintf(str, 24, "%.2f GFLOP/s", flopsd / 1000000000.0);
  else
    snprintf(str, 24, "%.2f MFLOP/s", flopsd / 1000000.0);
  return str;
}
