from pathlib import Path
import sys


NEW_CREATE = """	virtual RID texture_2d_create(const Ref<Image> &p_image) override {
		RID texture = RSG::texture_storage->texture_allocate();
		if (Thread::get_caller_id() == server_thread || RSG::rasterizer->can_create_resources_async()) {
			RSG::texture_storage->texture_2d_initialize(texture, p_image);
		} else {
			Ref<Image> snapshot;
			if (p_image.is_valid()) {
				snapshot = p_image->duplicate();
			}
			command_queue.push(RSG::texture_storage, &RendererTextureStorage::texture_2d_initialize, texture, snapshot);
		}
		return texture;
	}"""

NEW_UPDATE = """	virtual void texture_2d_update(RID p_texture, const Ref<Image> &p_image, int p_layer) override {
		WRITE_ACTION
		if (ASYNC_COND_PUSH) {
			// Retaining the caller's Image allows a later atlas write to race
			// this command. An independent Image shares its pixels copy-on-write.
			Ref<Image> snapshot;
			if (p_image.is_valid()) {
				snapshot = p_image->duplicate();
			}
			command_queue.push(RSG::texture_storage, &RendererTextureStorage::texture_2d_update, p_texture, snapshot, p_layer);
		} else {
			command_queue.flush_if_pending();
			RSG::texture_storage->texture_2d_update(p_texture, p_image, p_layer);
		}
	}"""


def patch(root):
    header = root / "servers/rendering/rendering_server_default.h"
    source = header.read_text(encoding="utf-8")
    replacements = (
        ('#include "core/object/worker_thread_pool.h"', '#include "core/io/image.h"\n#include "core/object/worker_thread_pool.h"'),
        ("\tFUNCRIDTEX1(texture_2d, const Ref<Image> &)", NEW_CREATE),
        ("\tFUNC3(texture_2d_update, RID, const Ref<Image> &, int)", NEW_UPDATE),
    )
    if NEW_CREATE in source and NEW_UPDATE in source:
        return
    for existing, replacement in replacements:
        if source.count(existing) != 1:
            raise SystemExit(f"Could not match the pinned 4.7.2 engine source: {existing}")
        source = source.replace(existing, replacement)
    header.write_text(source, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    patch(Path(sys.argv[1]).resolve())
