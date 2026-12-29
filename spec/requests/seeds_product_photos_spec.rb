# frozen_string_literal: true

require 'rails_helper'

describe 'Importing seed packet photos from Open Products Facts' do
  include Devise::Test::IntegrationHelpers

  let(:member) { create(:member) }
  let(:seed) { create(:seed, owner: member, barcode: '0681131094924') }
  let(:product) do
    {
      status: 1, product: {
        product_name: 'Seed packet',
        image_front_small_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/front_en.3.200.jpg',
        image_front_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/front_en.3.400.jpg',
        image_back_small_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/back_en.2.200.jpg',
        image_back_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/back_en.2.400.jpg',
        images: {
          '1' => { sizes: { '100' => {}, '400' => {} } },
          '2' => { sizes: { '100' => {}, '400' => {} } },
          '3' => { sizes: { '100' => {}, '400' => {}, 'full' => {} } },
          'front_en' => { imgid: '1', rev: '3', sizes: { full: {} } },
          'back_en' => { imgid: '2', rev: '2', sizes: { full: {} } }
        }
      }
    }
  end
  let(:connection) { instance_double(Faraday::Connection) }
  let(:response_from_provider) { instance_double(Faraday::Response, success?: true, body: product.to_json) }

  before do
    allow(Faraday).to receive(:new).and_call_original
    allow(Faraday).to receive(:new).with(url: 'https://world.openproductsfacts.org', request: { timeout: 5, open_timeout: 3 }).and_return(connection)
    allow(connection).to receive(:get).and_return(response_from_provider)
    sign_in member
  end

  def import_photo(**body)
    post import_product_photo_seed_path(seed, format: :json), params: body.to_json,
                                                       headers: { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }
  end

  context 'when importing the front photo' do
    before { import_photo }

    it('creates the photo') { expect(response).to have_http_status(:created) }
    it('attaches a photo labelled front') { expect(seed.photo_associations.last.label).to eq('front') }
    it('credits Open Products Facts contributors') { expect(seed.photos.last.author_name).to eq('Open Products Facts contributors') }
    it('links to the original product') { expect(seed.photos.last.link_url).to eq('https://world.openproductsfacts.org/product/0681131094924') }
    it('retains the original licence') { expect(seed.photos.last.license_url).to eq('https://creativecommons.org/licenses/by-sa/3.0/deed.en') }
    it('saves the full-resolution image') { expect(seed.photos.last.fullsize_url).to end_with('/front_en.3.full.jpg') }
  end

  it('does not duplicate the front photo on a retry') do
    import_photo
    expect { import_photo }.not_to change { seed.photos.count }
  end

  it('imports a selected rear image with its label') do
    import_photo(side: 'back')
    expect(seed.photo_associations.last.label).to eq('back')
  end

  it('saves the full-resolution rear image') do
    import_photo(side: 'back')
    expect(seed.photos.last.fullsize_url).to end_with('/back_en.2.full.jpg')
  end

  it('lists additional images for the picker') do
    get product_photos_seed_path(seed, format: :json)
    expect(response.parsed_body['photos']).to include(hash_including('id' => '3'))
  end

  it('imports an additional image at its original resolution') do
    import_photo(image_id: '3')
    expect(seed.photos.last.fullsize_url).to eq('https://images.openproductsfacts.org/images/products/068/113/109/4924/3.jpg')
  end

  it('rejects an image ID missing from the provider response') do
    import_photo(image_id: '4')
    expect(response).to have_http_status(:unprocessable_content)
  end

  it('rejects a selected image without a full-size version') do
    product[:product][:images]['back_en'][:sizes].delete(:full)
    allow(connection).to receive(:get).and_return(instance_double(Faraday::Response, success?: true, body: product.to_json))
    import_photo(side: 'back')
    expect(response).to have_http_status(:unprocessable_content)
  end

  it('rejects an unsupported photo side') do
    import_photo(side: 'other')
    expect(response).to have_http_status(:unprocessable_content)
  end

  context 'when the viewer does not own the seed' do
    before { sign_in create(:member) }

    it('cannot import a photo') do
      expect { import_photo }.not_to change(Photo, :count)
    end

    it('rejects the import request') do
      import_photo
      expect(response).to have_http_status(:forbidden)
    end

    it('cannot load the other-photo picker') do
      get product_photos_seed_path(seed, format: :json)
      expect(response).to have_http_status(:forbidden)
    end

  end
end
