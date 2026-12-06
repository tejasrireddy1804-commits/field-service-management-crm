import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getMarkers from '@salesforce/apex/FieldServiceMapController.getMarkers';

export default class FieldServiceMap extends LightningElement {
    filter = 'All';
    markers = [];
    errorMessage;
    isLoading = true;
    wiredResult;

    @wire(getMarkers)
    wiredMarkers(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.markers = data;
            this.errorMessage = undefined;
        } else if (error) {
            this.markers = [];
            this.errorMessage = error.body ? error.body.message : 'Could not load the map data.';
        }
        this.isLoading = false;
    }

    get filterOptions() {
        return [
            { label: 'All', value: 'All' },
            { label: 'Technicians', value: 'Technician' },
            { label: 'Open jobs', value: 'Job' }
        ];
    }

    get visibleMarkers() {
        return this.markers.filter(
            (m) => this.filter === 'All' || m.kind === this.filter
        );
    }

    get mapMarkers() {
        return this.visibleMarkers.map((m) => ({
            location: { Latitude: m.latitude, Longitude: m.longitude },
            title: m.title,
            description: m.description,
            value: m.id,
            icon: m.kind === 'Technician' ? 'standard:user' : 'standard:work_order'
        }));
    }

    get technicianCount() {
        return this.markers.filter((m) => m.kind === 'Technician').length;
    }

    get jobCount() {
        return this.markers.filter((m) => m.kind === 'Job').length;
    }

    get hasMarkers() {
        return this.visibleMarkers.length > 0;
    }

    handleFilterChange(event) {
        this.filter = event.detail.value;
    }

    handleRefresh() {
        this.isLoading = true;
        refreshApex(this.wiredResult).finally(() => {
            this.isLoading = false;
        });
    }
}