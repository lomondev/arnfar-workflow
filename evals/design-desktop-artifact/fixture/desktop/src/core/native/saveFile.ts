import { save } from "@tauri-apps/plugin-dialog";

/** Asks the user where to save a file. Resolves to the chosen path, or null when the dialog was cancelled. */
export async function pickSavePath(defaultName: string, extension: string): Promise<string | null> {
  return save({ defaultPath: defaultName, filters: [{ name: extension.toUpperCase(), extensions: [extension] }] });
}
