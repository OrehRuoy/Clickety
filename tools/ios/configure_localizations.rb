#!/usr/bin/env ruby
# Clickety: configure canonical iOS .lproj localizations on Godot's exported Xcode project (CI only).
# Ensures both the main app and ClicketyWidget contain the exact 11 canonical locales
# (no es-ES, es_ES, es_MX, zh_Hant, or ru duplicates).
require 'xcodeproj'
require 'fileutils'

proj_path = ARGV[0]
abort 'usage: configure_localizations.rb <build/Clickety.xcodeproj>' if proj_path.nil? || proj_path.empty?

LOCALES = %w[en ja de zh-Hant ko sv da nb nl es es-MX].freeze
BAD_LPROJS = %w[es-ES.lproj es_ES.lproj es_MX.lproj zh_Hant.lproj zh-TW.lproj zh-HK.lproj no.lproj ru.lproj].freeze

srcroot = File.dirname(File.expand_path(proj_path))
project = Xcodeproj::Project.open(proj_path)

def fail!(msg)
  warn "ERROR (configure_localizations): #{msg}"
  exit 1
end

# 1) Remove any non-canonical .lproj folders emitted by exporters
[srcroot, File.join(srcroot, 'Clickety'), File.join(srcroot, 'ClicketyWidget')].each do |base|
  next unless Dir.exist?(base)
  BAD_LPROJS.each do |bad|
    path = File.join(base, bad)
    if Dir.exist?(path)
      puts "Removing non-canonical lproj: #{path}"
      FileUtils.rm_rf(path)
    end
  end
end

# Clean dangling Xcode file references pointing at non-canonical lproj folders
project.files.dup.each do |ref|
  p = ref.path.to_s
  next unless BAD_LPROJS.any? { |b| p.include?(b) }
  puts "Removing stale Xcode ref: #{p}"
  ref.remove_from_project
end

def add_variant_group(project, target, group_obj, folder_dir, filename)
  # Remove existing variant group with the same name under group_obj to keep script idempotent
  existing = group_obj.children.find { |c| c.isa == 'PBXVariantGroup' && c.name == filename }
  if existing
    target.resources_build_phase.remove_file_reference(existing)
    existing.clear
    existing.remove_from_project
  end
  vg = project.new(Xcodeproj::Project::Object::PBXVariantGroup)
  vg.name = filename
  vg.source_tree = '<group>'
  group_obj.children << vg
  LOCALES.each do |loc|
    lproj_dir = "#{loc}.lproj"
    full = File.join(folder_dir, lproj_dir, filename)
    fail!("missing localization file: #{full}") unless File.exist?(full)
    ref = vg.new_reference("#{lproj_dir}/#{filename}")
    ref.name = loc
    ref.last_known_file_type = 'text.plist.strings'
  end
  target.resources_build_phase.add_file_reference(vg, true)
  puts "Added PBXVariantGroup #{filename} (#{LOCALES.size} locales) to #{target.name}"
end

def set_plist_localizations(plist_path)
  fail!("Info.plist missing: #{plist_path}") unless File.exist?(plist_path)
  plist = Xcodeproj::Plist.read_from_path(plist_path)
  plist['CFBundleDevelopmentRegion'] = 'en'
  plist['CFBundleLocalizations'] = LOCALES.dup
  Xcodeproj::Plist.write_to_path(plist, plist_path)
  puts "Updated CFBundleLocalizations in #{plist_path}"
end

resolve = ->(v) { v.to_s.gsub('$(SRCROOT)/', '').gsub('$(SRCROOT)', '').gsub('"', '') }

# 2) Main app target: InfoPlist.strings for all 11 locales + CFBundleLocalizations
app = project.targets.find { |t| t.respond_to?(:product_type) && t.product_type == 'com.apple.product-type.application' }
fail!("no application target in #{proj_path}") unless app
release = app.build_configurations.find { |c| c.name == 'Release' } || fail!('app has no Release configuration')
info_rel = resolve.call(release.build_settings['INFOPLIST_FILE'])
info_path = File.join(srcroot, info_rel)
app_dir = File.dirname(info_rel)
app_abs = File.join(srcroot, app_dir)
app_group = project.main_group.children.find { |g| g.respond_to?(:path) && g.path == app_dir } || project.main_group

LOCALES.each do |loc|
  dir = File.join(app_abs, "#{loc}.lproj")
  FileUtils.mkdir_p(dir)
  ip_strings = File.join(dir, 'InfoPlist.strings')
  File.write(ip_strings, "\"CFBundleDisplayName\" = \"Clickety\";\n")
end
add_variant_group(project, app, app_group, app_abs, 'InfoPlist.strings')
set_plist_localizations(info_path)

# 3) Widget target (if present): Localizable.strings for all 11 locales + CFBundleLocalizations
widget = project.targets.find { |t| t.name == 'ClicketyWidget' }
if widget
  wabs = File.join(srcroot, 'ClicketyWidget')
  wgroup = project.main_group.find_subpath('ClicketyWidget', true)
  wgroup.set_source_tree('<group>')
  wgroup.set_path('ClicketyWidget')
  add_variant_group(project, widget, wgroup, wabs, 'Localizable.strings')
  set_plist_localizations(File.join(wabs, 'Info.plist'))
else
  puts 'ClicketyWidget target not present; skipped widget localizations.'
end

# 4) Project knownRegions
known = ['en', 'Base'] + (LOCALES - ['en'])
project.root_object.attributes ||= {}
project.root_object.known_regions = known
puts "Set knownRegions = #{known.join(', ')}"

project.save
puts 'Localization configuration complete.'
