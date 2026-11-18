# onnxruntime for macOS, for automatic Arabic tashkeel (libtashkeel) in the voice calls.
#
# The sherpa-onnx macOS library has its own onnxruntime built in but keeps it private, so the
# app ships Microsoft's official onnxruntime dylib as well. CocoaPods downloads Microsoft's NuGet
# package once (checked against its SHA-256), joins the arm64 and x86_64 builds into one
# universal dylib, and embeds it in SYNAPSE.app/Contents/Frameworks.
# lib/core/tts/data/engine/ort_tashkeel.dart opens it from there.
#
# This dylib needs macOS 13.3 or later. On an older Mac it is not loaded, and the voices
# still speak without automatic tashkeel.
ORT_VERSION = '1.22.0'

Pod::Spec.new do |s|
  s.name     = 'onnxruntime_mac'
  s.version  = ORT_VERSION
  s.summary  = 'ONNX Runtime dylib for macOS (official Microsoft build).'
  s.homepage = 'https://github.com/microsoft/onnxruntime'
  s.license  = { :type => 'MIT', :file => 'LICENSE' }
  s.author   = { 'ONNX Runtime' => 'onnxruntime@microsoft.com' }
  s.source   = {
    :http => "https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/#{ORT_VERSION}/microsoft.ml.onnxruntime.#{ORT_VERSION}.nupkg",
    :type => 'zip',
    :sha256 => 'd571e63a2329baacb713f441e65ad75284de354db6e1ac435fe4bebbb417986a',
  }
  s.platform = :osx, '10.15'

  # One universal dylib with its install name set to the file name that CocoaPods embeds,
  # then signed again because install_name_tool changes the binary.
  s.prepare_command = <<-CMD
    set -e
    lipo -create runtimes/osx-arm64/native/libonnxruntime.dylib runtimes/osx-x64/native/libonnxruntime.dylib -output libonnxruntime.dylib
    install_name_tool -id @rpath/libonnxruntime.dylib libonnxruntime.dylib
    codesign --force --sign - libonnxruntime.dylib
    rm -rf runtimes build buildTransitive
  CMD

  s.vendored_libraries = 'libonnxruntime.dylib'
  s.preserve_paths     = 'LICENSE', 'ThirdPartyNotices.txt'
end
