# frozen_string_literal: true

class CropHierarchyValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, ancestor)
    path = [record]
    while ancestor
      if path.include?(ancestor)
        record.errors.add(attribute, :circular_crop_hierarchy, path: (path + [ancestor]).map(&:name).join(' → '))
        return
      end

      path << ancestor
      ancestor = ancestor.parent
    end
  end
end
