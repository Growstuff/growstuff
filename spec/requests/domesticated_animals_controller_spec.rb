# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimalsController do
  let(:member) { create(:member) }
  let(:animal) { create(:domesticated_animal, owner: member) }
  let(:attributes) { { name: 'Henrietta', species: 'Gallus gallus domesticus', category: 'chicken' } }

  context 'when the feature is disabled' do
    before { sign_in member }

    it 'does not show animal pages' do
      get domesticated_animal_path(animal)
      expect(response).to have_http_status(:not_found)
    end

    it 'does not create animals' do
      expect { post domesticated_animals_path, params: { domesticated_animal: attributes } }.not_to change(DomesticatedAnimal, :count)
    end

    it 'does not show animals on profiles' do
      animal
      get member_path(member)
      expect(response.body).not_to include domesticated_animal_path(animal)
    end

    it 'does not include animals in member stats' do
      create_list(:domesticated_animal, 2, owner: member)
      get member_path(member)
      expect(Capybara.string(response.body)).to have_no_css('#stats-collapse a[href$="#domesticated-animals"]')
    end

    it 'does not offer animals in job suggestions' do
      animal
      get job_suggestions_path, params: { q: 'Henri' }
      expect(response.parsed_body).to be_empty
    end

    it 'does not accept an animal link for a job' do
      expect do
        post jobs_path, params: { job: { name: 'Feed', jobbable_type: 'DomesticatedAnimal', jobbable_id: animal.id } }
      end.not_to change(Job, :count)
    end

    it 'does not list a member\'s animals' do
      get member_domesticated_animals_path(member)
      expect(response).to have_http_status(:not_found)
    end

    it 'does not open the animal photo picker' do
      get new_photo_path(format: :json), params: { type: 'domesticated_animal', id: animal.id }
      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when enabled for a member' do
    before do
      Feature.find(:domesticated_animals).enable_member(member)
      sign_in member
    end

    it 'shows the creation form' do
      get new_domesticated_animal_path
      expect(response).to have_http_status(:ok)
    end

    it 'provides the form without a page layout for the dialog' do
      get new_domesticated_animal_path, params: { dialog: 'true' }
      expect(Capybara.string(response.body)).to have_css('form#new_domesticated_animal input[name="dialog"][value="true"]', visible: :all)
    end

    it 'keeps validation errors in the dialog form' do
      post domesticated_animals_path, params: { dialog: 'true', domesticated_animal: attributes.merge(name: '') }
      expect(Capybara.string(response.body)).to have_css('form#new_domesticated_animal .invalid-feedback')
    end

    it 'creates an animal owned by the signed-in member' do
      post domesticated_animals_path, params: { domesticated_animal: attributes.merge(owner_id: create(:member).id) }
      expect(member.domesticated_animals.pluck(:name)).to eq ['Henrietta']
    end

    it 'saves the breed' do
      post domesticated_animals_path, params: { domesticated_animal: attributes.merge(breed: 'Rhode Island Red') }
      expect(member.domesticated_animals.last.breed).to eq 'Rhode Island Red'
    end

    it 'saves what it is kept for' do
      post domesticated_animals_path, params: { domesticated_animal: attributes.merge(kept_for: 'hunting mice') }
      expect(member.domesticated_animals.last.kept_for).to eq 'hunting mice'
    end

    it 'shows what it is kept for on its page' do
      animal.update!(kept_for: 'hunting mice')
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css('dd', text: 'Hunting mice')
    end

    it 'shows the breed on its page' do
      animal.update!(breed: 'Rhode Island Red')
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css('dd', text: 'Rhode Island Red')
    end

    context 'with a bird that is not an egg layer' do
      let(:hen) { create(:domesticated_animal, owner: member, category: 'chicken', lays_eggs: false) }

      it 'says it is recorded as not laying eggs' do
        get domesticated_animal_path(hen)
        expect(Capybara.string(response.body)).to have_css('dt', text: 'Lays eggs')
      end

      it 'says nothing about eggs for an animal that is not a bird' do
        get domesticated_animal_path(create(:domesticated_animal, owner: member, category: 'cat'))
        expect(Capybara.string(response.body)).to have_no_css('dt', text: 'Lays eggs')
      end

      it 'says nothing about it for a bird that lays eggs' do
        hen.update!(lays_eggs: true)
        get domesticated_animal_path(hen)
        expect(Capybara.string(response.body)).to have_no_css('dt', text: 'Lays eggs')
      end
    end

    context 'when saving what an animal is kept for' do
      let(:goat) { attributes.merge(category: 'goat', species: 'Capra hircus', meat_animal: '1', dairy_animal: '1') }

      it 'saves a meat animal' do
        post domesticated_animals_path, params: { domesticated_animal: goat }
        expect(member.domesticated_animals.last).to be_meat_animal
      end

      it 'saves a dairy animal' do
        post domesticated_animals_path, params: { domesticated_animal: goat }
        expect(member.domesticated_animals.last).to be_dairy_animal
      end

      it 'saves a fibre animal' do
        post domesticated_animals_path, params: { domesticated_animal: goat.merge(category: 'sheep', fibre_animal: '1') }
        expect(member.domesticated_animals.last).to be_fibre_animal
      end

      it 'does not save a fibre animal for a kind that is not shorn' do
        post domesticated_animals_path, params: { domesticated_animal: goat.merge(category: 'cattle', fibre_animal: '1') }
        expect(member.domesticated_animals.last).not_to be_fibre_animal
      end

      it 'does not save a meat animal for a dog' do
        post domesticated_animals_path, params: { domesticated_animal: goat.merge(category: 'dog') }
        expect(member.domesticated_animals.last).not_to be_meat_animal
      end

      it 'does not save a dairy animal for a kind that is not milked' do
        post domesticated_animals_path, params: { domesticated_animal: goat.merge(category: 'chicken') }
        expect(member.domesticated_animals.last).not_to be_dairy_animal
      end
    end

    it 'says on its page what an animal is kept for' do
      animal.update!(meat_animal: true)
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css('dd', text: I18n.t('domesticated_animals.uses.meat').upcase_first)
    end

    it 'shows the animal' do
      get domesticated_animal_path(animal)
      expect(response).to have_http_status(:ok)
    end

    it 'shows a drawing of its kind of animal when it has no photo' do
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css("img.animal-profile-photo[src*='animals/chicken']")
    end

    it 'links the animal back to its owner\'s animals in the breadcrumbs' do
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css(".breadcrumb a[href='#{member_domesticated_animals_path(member)}']")
    end

    context 'when listing a member\'s animals' do
      let(:other) { create(:member) }

      it 'links to each of their animals' do
        animal
        get member_domesticated_animals_path(member)
        expect(Capybara.string(response.body)).to have_css("a[href='#{domesticated_animal_path(animal)}']")
      end

      it 'leaves out other people\'s animals' do
        other_animal = create(:domesticated_animal, owner: other)
        get member_domesticated_animals_path(member)
        expect(Capybara.string(response.body)).to have_no_css("a[href='#{domesticated_animal_path(other_animal)}']")
      end

      it 'offers to add an animal on their own list' do
        get member_domesticated_animals_path(member)
        expect(Capybara.string(response.body)).to have_css("a[href='#{new_domesticated_animal_path}']")
      end

      it 'does not offer to add an animal on someone else\'s list' do
        get member_domesticated_animals_path(other)
        expect(Capybara.string(response.body)).to have_no_css("a[href='#{new_domesticated_animal_path}']")
      end

      it 'shows the breed on the card' do
        animal.update!(breed: 'Rhode Island Red')
        get member_domesticated_animals_path(member)
        expect(Capybara.string(response.body)).to have_css('.animal-card', text: 'Rhode Island Red')
      end

      context 'with animals of different kinds' do
        before do
          create(:domesticated_animal, owner: member, name: 'Clucky', category: 'chicken')
          create(:domesticated_animal, owner: member, name: 'Bok', category: 'chicken')
          create(:domesticated_animal, owner: member, name: 'Dot', category: 'dog')
          get member_domesticated_animals_path(member)
        end

        it 'puts the birds under a heading' do
          expect(Capybara.string(response.body)).to have_css('.animal-shelf-bar h2', text: 'Birds')
        end

        it 'lists the chickens in the birds group' do
          expect(Capybara.string(response.body)).to have_css('.animal-shelf:first-of-type .animal-card', count: 2)
        end

        it 'leaves out groups with no animals' do
          expect(Capybara.string(response.body)).to have_no_css('.animal-shelf-bar h2', text: 'Farm animals')
        end
      end

      it 'shows what it is kept for on the card' do
        animal.update!(kept_for: 'hunting mice')
        get member_domesticated_animals_path(member)
        expect(Capybara.string(response.body)).to have_css('.animal-card', text: 'Hunting mice')
      end

      it 'does not show the scientific name on the card' do
        get member_domesticated_animals_path(create(:domesticated_animal, owner: member, species: 'Felis catus').owner)
        expect(Capybara.string(response.body)).to have_no_css('.animal-card', text: 'Felis catus')
      end

      it 'is not found for a member who has been deleted' do
        other.discard
        get member_domesticated_animals_path(other)
        expect(response).to have_http_status(:not_found)
      end
    end

    it 'shows animals below activity on the member profile' do
      animal
      create(:job, owner: member)
      get member_path(member)
      expect(Capybara.string(response.body)).to have_css('#content .row:has(#activity) + #domesticated-animals')
    end

    context 'with animal stats' do
      it 'links to the animals section for two animals' do
        create_list(:domesticated_animal, 2, owner: member)
        get member_path(member)
        expect(Capybara.string(response.body)).to have_css('#stats-collapse a[href$="#domesticated-animals"]')
      end

      it 'omits the animal entry for one animal' do
        animal
        get member_path(member)
        expect(Capybara.string(response.body)).to have_no_css('#stats-collapse a[href$="#domesticated-animals"]')
      end

      it 'omits the animal entry without animals' do
        get member_path(member)
        expect(Capybara.string(response.body)).to have_no_css('#stats-collapse a[href$="#domesticated-animals"]')
      end
    end

    it 'shows an empty jobs section without related jobs' do
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css('#jobs .notepad .notepad-drop-hint')
    end

    context 'with jobs linked to the animal' do
      let(:job) { create(:job, owner: member, jobbable: animal, name: 'Feed Henrietta') }

      it 'shows the related job' do
        job
        get domesticated_animal_path(animal)
        expect(Capybara.string(response.body)).to have_css('#jobs .notepad-job', text: job.name)
      end

      it 'includes completed jobs' do
        job.update!(finished: true)
        get domesticated_animal_path(animal)
        expect(Capybara.string(response.body)).to have_css('#jobs .notepad-job.done', text: job.name)
      end

      it 'excludes jobs for other animals' do
        other_animal = create(:domesticated_animal, owner: member)
        other_job = create(:job, owner: member, jobbable: other_animal, name: 'Walk Fido')
        get domesticated_animal_path(animal)
        expect(Capybara.string(response.body)).to have_no_css('#jobs .notepad-job', text: other_job.name)
      end

      it 'excludes unlinked jobs' do
        other_job = create(:job, owner: member, name: 'Water the garden')
        get domesticated_animal_path(animal)
        expect(Capybara.string(response.body)).to have_no_css('#jobs .notepad-job', text: other_job.name)
      end

      it 'prefills the shared notepad form with the animal' do
        get domesticated_animal_path(animal)
        expect(Capybara.string(response.body)).to have_css(
          "#jobs .notepad-add input[name='job[jobbable_id]'][value='#{animal.id}']", visible: :all
        )
      end

      it 'orders dated jobs before undated jobs' do
        job.update!(due_date: nil)
        earlier_job = create(:job, owner: member, jobbable: animal, name: 'Check water', due_date: Date.new(2026, 1, 1))
        get domesticated_animal_path(animal)
        expect(Capybara.string(response.body).all('#jobs .notepad-name').map(&:text)).to eq [earlier_job.name, job.name]
      end
    end

    it 'shows the edit form' do
      get edit_domesticated_animal_path(animal)
      expect(response).to have_http_status(:ok)
    end

    it 'updates the animal' do
      patch domesticated_animal_path(animal), params: { domesticated_animal: { name: 'Henny' } }
      expect(animal.reload.name).to eq 'Henny'
    end

    it 'saves an alignment when creating an animal' do
      post domesticated_animals_path, params: { domesticated_animal: attributes.merge(alignment: 'chaotic_good') }
      expect(member.domesticated_animals.last.alignment).to eq 'chaotic_good'
    end

    it 'updates the alignment' do
      patch domesticated_animal_path(animal), params: { domesticated_animal: { alignment: 'lawful_evil' } }
      expect(animal.reload.alignment).to eq 'lawful_evil'
    end

    it 'clears an alignment' do
      animal.update!(alignment: 'chaotic_evil')
      patch domesticated_animal_path(animal), params: { domesticated_animal: { alignment: '' } }
      expect(animal.reload.alignment).to be_nil
    end

    it 'shows the saved alignment' do
      animal.update!(alignment: 'true_neutral')
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css('dd', text: I18n.t('domesticated_animals.alignments.true_neutral'))
    end

    it 'renders validation errors' do
      post domesticated_animals_path, params: { domesticated_animal: attributes.merge(name: '') }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'deletes the animal' do
      delete domesticated_animal_path(animal)
      expect(DomesticatedAnimal.find_by(id: animal.id)).to be_nil
    end

    it 'goes to their animals after deleting one' do
      delete domesticated_animal_path(animal)
      expect(response).to redirect_to(member_domesticated_animals_path(member))
    end

    it 'offers to delete the animal when editing it' do
      get edit_domesticated_animal_path(animal)
      delete_form = "form.button_to[action='#{domesticated_animal_path(animal)}'] input[name='_method'][value='delete']"
      expect(Capybara.string(response.body)).to have_css(delete_form, visible: :all)
    end

    it 'shows animals on the member profile' do
      animal
      get member_path(member)
      expect(response.body).to include domesticated_animal_path(animal)
    end

    it 'offers only owned animals in post suggestions' do
      animal
      create(:domesticated_animal)
      get link_suggestions_posts_path(format: :json), params: { term: 'Henri' }
      expect(response.parsed_body['animals'].pluck('id')).to eq [animal.id]
    end

    it 'offers animals in job suggestions' do
      animal
      get job_suggestions_path, params: { q: 'Henri' }
      expect(response.parsed_body.pluck('jobbable_type')).to eq ['DomesticatedAnimal']
    end

    it 'creates a job linked to the animal' do
      post jobs_path, params: { job: { name: 'Feed Henrietta', jobbable_type: 'DomesticatedAnimal', jobbable_id: animal.id } }
      expect(member.jobs.last.jobbable).to eq animal
    end

    it 'keeps the animal link on the new job form' do
      get new_job_path(jobbable_type: 'DomesticatedAnimal', jobbable_id: animal.id)
      expect(Capybara.string(response.body)).to have_css('input[name="job[jobbable_id]"][type="hidden"]', visible: :all)
    end

    it 'renders animal links in post previews' do
      post preview_posts_path, params: { body: "Meet [Henrietta](animal:#{animal.id})" }, as: :json
      expect(response.body).to include domesticated_animal_path(animal)
    end

    it 'opens the animal photo picker' do
      get new_photo_path(format: :json), params: { type: 'domesticated_animal', id: animal.id }
      expect(response).to have_http_status(:ok)
    end

    it 'shows the animal on its photo page' do
      photo = create(:photo, owner: member)
      animal.photos << photo
      get photo_path(photo)
      expect(response.body).to include domesticated_animal_path(animal)
    end

    context 'with another member\'s animal' do
      let(:animal) { create(:domesticated_animal) }

      it 'does not allow editing' do
        patch domesticated_animal_path(animal), params: { domesticated_animal: { name: 'Stolen' } }
        expect(animal.reload.name).to eq 'Henrietta'
      end

      it 'does not allow deletion' do
        delete domesticated_animal_path(animal)
        expect(DomesticatedAnimal.find_by(id: animal.id)).to eq animal
      end

      it 'does not allow linking jobs' do
        expect do
          post jobs_path, params: { job: { name: 'Feed', jobbable_type: 'DomesticatedAnimal', jobbable_id: animal.id } }
        end.not_to change(Job, :count)
      end

      it 'does not open the photo picker' do
        get new_photo_path(format: :json), params: { type: 'domesticated_animal', id: animal.id }
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  context 'when enabled globally', flipper: :domesticated_animals do
    it 'shows animals to visitors' do
      get domesticated_animal_path(animal)
      expect(response).to have_http_status(:ok)
    end

    it 'shows related jobs to visitors' do
      job = create(:job, owner: member, jobbable: animal)
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_css('#jobs .notepad-job', text: job.name)
    end

    it 'does not offer visitors the add job form' do
      get domesticated_animal_path(animal)
      expect(Capybara.string(response.body)).to have_no_css('#jobs .notepad-add')
    end
  end
end
