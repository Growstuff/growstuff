# frozen_string_literal: true

require 'rails_helper'

describe SafeMarkdown do
  subject(:html) { described_class.to_html(markdown) }

  {
    'a script'                        => '[pea](javascript:alert(1))',
    'a script in mixed case'          => '[pea](JaVaScRiPt:alert(1))',
    'a script broken up by a tab'     => "[pea](java\tscript:alert(1))",
    'a script spelt with entities'    => '[pea](javascript&#58;alert(1))',
    'a script in a reference'         => "[pea][1]\n\n[1]: javascript:alert(1)",
    'a script set as an attribute'    => '[pea](https://example.com){: href="javascript:alert(1)"}',
    'a VBScript'                      => '[pea](vbscript:msgbox(1))',
    'a page in the address'           => '[pea](data:text/html,hello)',
    'a script in HTML'                => '<a href="javascript:alert(1)">pea</a>',
    'a script that runs when clicked' => '<a onclick="alert(1)">pea</a>'
  }.each do |kind, link|
    context "with a link to #{kind}" do
      let(:markdown) { link }

      it('leaves the text without the link') { expect(html).to include '<a>pea</a>' }
    end
  end

  {
    'a web address'           => 'https://example.com/?a=1',
    'an email address'        => 'mailto:pea@example.com',
    'a page on the site'      => '/crops/pea',
    'a part of the same page' => '#pea'
  }.each do |kind, address|
    context "with a link to #{kind}" do
      let(:markdown) { "[pea](#{address})" }

      it('keeps the link') { expect(html).to include %(<a href="#{address}">pea</a>) }
    end
  end

  context 'with a table' do
    let(:markdown) { "| Crop | Rows |\n|:--|--:|\n| Pea | 2 |" }

    it('keeps the table') { expect(html).to include '<td style="text-align:left;">Pea</td>' }
  end

  context 'with a photo in a post' do
    let(:markdown) { %(<div class="post-figure"><a href="/photos/1"><img src="https://example.com/1.jpg" alt="Pea"></a></div>) }

    it('keeps the photo') { expect(html).to include markdown }
  end
end
