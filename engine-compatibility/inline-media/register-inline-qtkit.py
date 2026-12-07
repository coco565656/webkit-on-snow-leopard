from pathlib import Path
import shutil
import sys

webcore, source = map(Path, sys.argv[1:])

def replace(relative, old, new):
    p = webcore / relative
    data = p.read_text()
    assert data.count(old) == 1, (relative, old)
    p.write_text(data.replace(old, new))

name = "MediaPlayerPrivateWK610QTKit.mm"
shutil.copy2(source, webcore / "platform/graphics" / name)
replace("page/SettingsDefaultValues.h",
        "USE(MEDIA_FOUNDATION))\nstatic const bool defaultMediaEnabled",
        "USE(MEDIA_FOUNDATION) || ENABLE(WK610_QTKIT_MEDIA))\nstatic const bool defaultMediaEnabled")
replace("platform/graphics/MediaPlayer.cpp", "static void buildMediaEnginesVector()\n",
        "#if ENABLE(WK610_QTKIT_MEDIA)\nvoid registerWK610QTKitMediaEngine(MediaEngineRegistrar);\n#endif\n\nstatic void buildMediaEnginesVector()\n")
replace("platform/graphics/MediaPlayer.cpp", "    ASSERT(mediaEngineVectorLock.isLocked());\n\n#if USE(AVFOUNDATION)",
        "    ASSERT(mediaEngineVectorLock.isLocked());\n\n#if ENABLE(WK610_QTKIT_MEDIA)\n    registerWK610QTKitMediaEngine(addMediaEngine);\n#endif\n\n#if USE(AVFOUNDATION)")
replace("platform/graphics/MediaPlayerEnums.h", "        MockMSE,\n", "        MockMSE,\n        WK610QTKit,\n")
project = "WebCore.xcodeproj/project.pbxproj"
file_id = "39C68975D0314B4C90169A01"
build_id = "39C68975D0314B4C90169A02"
old_entry = "\t\tDF9AFD7313FC31D80015FEB7 /* MediaPlayerPrivateAVFoundationObjC.mm in Sources */ ="
replace(project, old_entry, f"\t\t{build_id} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {name} */; }};\n" + old_entry)
old_entry = "\t\tDF9AFD7113FC31D80015FEB7 /* MediaPlayerPrivateAVFoundationObjC.mm */ ="
replace(project, old_entry, f"\t\t{file_id} /* {name} */ = {{isa = PBXFileReference; fileEncoding = 4; lastKnownFileType = sourcecode.cpp.objcpp; path = {name}; sourceTree = \"<group>\"; }};\n" + old_entry)
old_entry = "\t\t\t\tE4B41E0C0CBF90BD00AF2ECE /* MediaPlayer.cpp */,\n"
replace(project, old_entry, old_entry + f"\t\t\t\t{file_id} /* {name} */,\n")
old_entry = "\t\t\t\tDF9AFD7313FC31D80015FEB7 /* MediaPlayerPrivateAVFoundationObjC.mm in Sources */,\n"
replace(project, old_entry, old_entry + f"\t\t\t\t{build_id} /* {name} in Sources */,\n")
