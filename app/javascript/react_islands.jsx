// Entry point for the React "islands": small React components mounted into
// server-rendered pages. Rails renders an empty element with
// data-react-component="Name" and data-props='{...}' (see the react_component
// helper); this finds each one and mounts the matching component.
//
// To add a component: create it in ./components and register it below.
import AlternateNames from './components/AlternateNames';
import AnimalDialog from './components/AnimalDialog';
import AnimalEggsDialog from './components/AnimalEggsDialog';
import AnimalWeightDialog from './components/AnimalWeightDialog';
import ApiTokenCopy from './components/ApiTokenCopy';
import BarcodeInlineScanner from './components/BarcodeInlineScanner';
import AuthDialog from './components/AuthDialog';
import CardPhotoDialog from './components/CardPhotoDialog';
import CropFilterPicker from './components/CropFilterPicker';
import EmailStep from './components/EmailStep';
import FediConnect from './components/FediConnect';
import FeedMore from './components/FeedMore';
import FirstStepsPlanter from './components/FirstStepsPlanter';
import GardenCards from './components/GardenCards';
import GardenLayout from './components/GardenLayout';
import GardenPicker from './components/GardenPicker';
import GardenPlanter from './components/GardenPlanter';
import GrowingTable from './components/GrowingTable';
import HarvestChart from './components/HarvestChart';
import JobPicker from './components/JobPicker';
import LocationPicker from './components/LocationPicker';
import NurseryChip from './components/NurseryChip';
import NurseryPlanter from './components/NurseryPlanter';
import PhotoDialog from './components/PhotoDialog';
import PhotoPicker from './components/PhotoPicker';
import PlantPicker from './components/PlantPicker';
import RecordDialog from './components/RecordDialog';
import PlantingPicker from './components/PlantingPicker';
import PlantingActions from './components/PlantingActions';
import PlantingOrigin from './components/PlantingOrigin';
import PlantingOriginFields from './components/PlantingOriginFields';
import PlantingRating from './components/PlantingRating';
import PostEditor from './components/PostEditor';
import SeasonSuggestions from './components/SeasonSuggestions';
import SeedProductLookup from './components/SeedProductLookup';
import UseMyLocation from './components/UseMyLocation';
import SeedLibrary from './components/SeedLibrary';
import ScientificNames from './components/ScientificNames';
import SeedStack from './components/SeedStack';
import FeedComments from './components/FeedComments';
import PrivateMessages from './components/PrivateMessages';
import {mountIslands, registerIslands} from './islands';

registerIslands({AlternateNames, AnimalDialog, AnimalEggsDialog, AnimalWeightDialog, ApiTokenCopy, AuthDialog, BarcodeInlineScanner, CardPhotoDialog, CropFilterPicker, EmailStep, FediConnect, FeedComments, FeedMore, FirstStepsPlanter, GardenCards, GardenLayout, GardenPicker, GardenPlanter, GrowingTable, HarvestChart, JobPicker, LocationPicker, NurseryChip, NurseryPlanter, PhotoDialog, PhotoPicker, PlantPicker, PlantingActions, PlantingOrigin, PlantingOriginFields, PlantingPicker, PlantingRating, PostEditor, PrivateMessages, RecordDialog, ScientificNames, SeasonSuggestions, SeedLibrary, SeedProductLookup, SeedStack, UseMyLocation});

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', () => mountIslands());
} else {
  mountIslands();
}
