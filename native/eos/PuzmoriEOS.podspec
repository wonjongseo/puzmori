Pod::Spec.new do |s|
  s.name = 'PuzmoriEOS'
  s.version = '1.0.0'
  s.summary = 'Puzmori bridge for Epic Online Services (developer-supplied SDK)'
  s.homepage = 'https://github.com/wonjongseo/puzmori'
  s.license = { :type => 'Proprietary' }
  s.author = 'Puzmori'
  s.source = { :path => '.' }
  s.platform = :ios, '13.0'
  s.source_files = 'bridge.cpp'
  s.vendored_frameworks = 'sdk/ios/EOSSDK.xcframework'
  s.pod_target_xcconfig = {
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'HEADER_SEARCH_PATHS' => '"$(PODS_TARGET_SRCROOT)/sdk/ios/include"'
  }
  s.libraries = 'c++'
end
