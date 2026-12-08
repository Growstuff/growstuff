import Chartkick from 'chartkick';
import Chart from 'chart.js/auto';
// Draws the time axis for charts of dates.
import 'chartjs-adapter-date-fns';

Chartkick.use(Chart);
window.Chartkick = Chartkick;
